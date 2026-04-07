import 'dart:convert';
import 'dart:developer';
import 'dart:typed_data';

import 'package:crypto/crypto.dart' as crypto_lib;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;

import '../config.dart';
import '../credentials/credential_store.dart';
import '../crypto/keypair_service_base.dart';
import '../providers.dart';

final vpHandlerProvider = Provider<VPHandler>((ref) {
  return VPHandler(
    credentialStore: ref.read(credentialStoreProvider),
    keypairService: ref.read(keypairServiceProvider),
  );
});

/// Parsed OpenID4VP Authorization Request from a verifier.
class VPAuthorizationRequest {
  final String responseType;
  final String clientId;
  final String responseMode;
  final String responseUri;
  final String nonce;
  final String state;
  final List<RequestedCredential> requestedCredentials;

  VPAuthorizationRequest({
    required this.responseType,
    required this.clientId,
    required this.responseMode,
    required this.responseUri,
    required this.nonce,
    required this.state,
    required this.requestedCredentials,
  });

  factory VPAuthorizationRequest.fromJson(Map<String, dynamic> json) {
    final creds = <RequestedCredential>[];
    final dcql = json['dcql_query'] as Map<String, dynamic>?;
    if (dcql != null) {
      final credentials = dcql['credentials'] as List<dynamic>? ?? [];
      for (final c in credentials) {
        final meta = c['meta'] as Map<String, dynamic>? ?? {};
        final vctValues = (meta['vct_values'] as List<dynamic>?)?.cast<String>() ?? [];
        final claims = (c['claims'] as List<dynamic>?)
                ?.map((cl) => ((cl as Map)['path'] as List).first as String)
                .toList() ??
            [];
        creds.add(RequestedCredential(
          id: c['id'] as String,
          format: c['format'] as String,
          vctValues: vctValues,
          requestedClaims: claims,
        ));
      }
    }

    return VPAuthorizationRequest(
      responseType: json['response_type'] as String? ?? 'vp_token',
      clientId: json['client_id'] as String? ?? '',
      responseMode: json['response_mode'] as String? ?? 'direct_post',
      responseUri: json['response_uri'] as String? ?? '',
      nonce: json['nonce'] as String? ?? '',
      state: json['state'] as String? ?? '',
      requestedCredentials: creds,
    );
  }
}

class RequestedCredential {
  final String id;
  final String format;
  final List<String> vctValues;
  final List<String> requestedClaims;

  RequestedCredential({
    required this.id,
    required this.format,
    required this.vctValues,
    required this.requestedClaims,
  });
}

/// Matched credential ready for presentation.
class MatchedCredential {
  final StoredCredential stored;
  final RequestedCredential request;

  MatchedCredential({required this.stored, required this.request});
}

/// Handles the OpenID4VP presentation flow.
class VPHandler {
  final CredentialStore credentialStore;
  final KeypairServiceBase keypairService;

  VPHandler({
    required this.credentialStore,
    required this.keypairService,
  });

  static const _log = 'idonce.oid4vp';

  /// Fetches the authorization request from the request_uri.
  Future<VPAuthorizationRequest> fetchAuthorizationRequest(String requestUri) async {
    log('fetchAuthorizationRequest: requestUri=$requestUri', name: _log);
    final response = await http.get(Uri.parse(requestUri)).timeout(httpTimeout);
    log('GET $requestUri -> ${response.statusCode}, bodyLen=${response.body.length}', name: _log);
    if (response.statusCode != 200) {
      throw Exception('Failed to fetch authorization request: ${response.statusCode}');
    }
    final authReq = VPAuthorizationRequest.fromJson(
      jsonDecode(response.body) as Map<String, dynamic>,
    );
    log('fetchAuthorizationRequest: clientId=${authReq.clientId}, '
        'responseMode=${authReq.responseMode}, nonce=${authReq.nonce}, '
        'state=${authReq.state}, requestedCredentials=${authReq.requestedCredentials.length}',
        name: _log);
    return authReq;
  }

  /// Matches requested credentials against the credential store.
  Future<List<MatchedCredential>> matchCredentials(VPAuthorizationRequest authReq) async {
    final all = await credentialStore.getAll();
    log('matchCredentials: totalStored=${all.length}, requested=${authReq.requestedCredentials.length}', name: _log);
    final matches = <MatchedCredential>[];

    for (final req in authReq.requestedCredentials) {
      for (final stored in all) {
        if (stored.isExpired) continue;
        if (req.vctValues.contains(stored.vct)) {
          matches.add(MatchedCredential(stored: stored, request: req));
          break;
        }
      }
    }

    log('matchCredentials: matches=${matches.length}', name: _log);
    return matches;
  }

  /// Builds and submits a VP response with selective disclosure + Key Binding JWT.
  Future<bool> submitPresentation({
    required VPAuthorizationRequest authReq,
    required List<MatchedCredential> matches,
    required List<String> selectedClaims,
  }) async {
    log('submitPresentation: clientId=${authReq.clientId}, matches=${matches.length}, '
        'selectedClaims=$selectedClaims', name: _log);
    if (matches.isEmpty) {
      log('submitPresentation: return false — no matches', name: _log);
      return false;
    }

    final match = matches.first;
    final credential = match.stored.rawCredential;

    // Build presentation: filter disclosures to only selected claims
    final presentation = _buildSelectivePresentation(
      credential,
      selectedClaims,
    );

    // Build Key Binding JWT
    log('submitPresentation: creating KB-JWT for audience=${authReq.clientId}', name: _log);
    final kbJWT = await _buildKeyBindingJWT(
      audience: authReq.clientId,
      nonce: authReq.nonce,
      sdHashInput: presentation,
    );
    log('submitPresentation: KB-JWT created, len=${kbJWT.length}', name: _log);

    // Final presentation: <filtered-sd-jwt>~<kb-jwt>
    final fullPresentation = '$presentation$kbJWT';

    // Submit via direct_post
    final postUri = authReq.responseUri;
    log('submitPresentation: POST $postUri', name: _log);
    final response = await http.post(
      Uri.parse(postUri),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode({
        'vp_token': fullPresentation,
        'state': authReq.state,
        'presentation_submission': {
          'id': 'ps_${authReq.state}',
          'definition_id': 'dcql',
          'descriptor_map': matches.map((m) => {
                'id': m.request.id,
                'path': r'$',
                'format': 'dc+sd-jwt',
              }).toList(),
        },
      }),
    ).timeout(httpTimeout);

    log('POST $postUri -> ${response.statusCode}, bodyLen=${response.body.length}', name: _log);

    if (response.statusCode != 200) {
      log('submitPresentation: return false — HTTP ${response.statusCode}', name: _log);
      return false;
    }
    final body = jsonDecode(response.body) as Map<String, dynamic>;
    final accepted = body['accepted'] == true;
    if (!accepted) {
      log('submitPresentation: return false — accepted=$accepted', name: _log);
    } else {
      log('submitPresentation: accepted', name: _log);
    }
    return accepted;
  }

  /// Filters disclosures to only include selected claims.
  String _buildSelectivePresentation(String credential, List<String> selectedClaims) {
    // Parse: <jwt>~<d1>~<d2>~...~
    final trimmed = credential.endsWith('~')
        ? credential.substring(0, credential.length - 1)
        : credential;
    final parts = trimmed.split('~');

    if (parts.isEmpty) return credential;

    final issuerJWT = parts[0];
    final disclosures = parts.sublist(1);

    // Filter disclosures: decode each, check if claim name is in selectedClaims.
    // If no selective disclosure requested (all selected), include all disclosures.
    log('selectivePresentation: ${disclosures.length} disclosures, selectedClaims=$selectedClaims', name: _log);
    if (selectedClaims.isEmpty) {
      log('selectivePresentation: no filter, including all ${disclosures.length} disclosures', name: _log);
      return '$issuerJWT~${disclosures.join("~")}~';
    }

    final filtered = <String>[];
    for (final d in disclosures) {
      if (d.isEmpty) continue;
      try {
        // Disclosures are base64url-encoded JSON arrays: [salt, name, value]
        final normalized = base64Url.normalize(d);
        final bytes = base64Url.decode(normalized);
        final arr = jsonDecode(utf8.decode(bytes)) as List;
        if (arr.length == 3) {
          final claimName = arr[1] as String;
          if (selectedClaims.contains(claimName)) {
            filtered.add(d);
          }
        }
      } catch (e, st) {
        // If we can't decode, include the disclosure as-is to avoid dropping valid data
        log('selectivePresentation: failed to decode disclosure, including as-is: $e',
            name: _log, level: 1000, stackTrace: st);
        filtered.add(d);
      }
    }

    log('selectivePresentation: filtered ${filtered.length}/${disclosures.length} disclosures', name: _log);

    // If filtering removed everything, fall back to including all disclosures
    if (filtered.isEmpty && disclosures.isNotEmpty) {
      log('selectivePresentation: filter removed all, falling back to all disclosures', name: _log);
      return '$issuerJWT~${disclosures.join("~")}~';
    }

    return '$issuerJWT~${filtered.join("~")}~';
  }

  Future<String> _buildKeyBindingJWT({
    required String audience,
    required String nonce,
    required String sdHashInput,
  }) async {
    final now = DateTime.now().millisecondsSinceEpoch ~/ 1000;

    // Compute sd_hash: SHA-256 of everything before the KB-JWT
    final sdHashBytes = utf8.encode(sdHashInput);
    // We need SHA-256 — use the crypto package
    final digest = _sha256(sdHashBytes);
    final sdHash = base64Url.encode(digest).replaceAll('=', '');

    final header = {
      'alg': 'ES256',
      'typ': 'kb+jwt',
    };

    final payload = {
      'aud': audience,
      'nonce': nonce,
      'iat': now,
      'sd_hash': sdHash,
    };

    final headerB64 = _b64Encode(jsonEncode(header));
    final payloadB64 = _b64Encode(jsonEncode(payload));
    final signingInput = '$headerB64.$payloadB64';

    final signature = await keypairService.sign(
      Uint8List.fromList(utf8.encode(signingInput)),
    );

    final sigB64 = base64Url.encode(signature).replaceAll('=', '');
    return '$signingInput.$sigB64';
  }

  String _b64Encode(String input) {
    return base64Url.encode(utf8.encode(input)).replaceAll('=', '');
  }

  List<int> _sha256(List<int> data) {
    return crypto_lib.sha256.convert(data).bytes;
  }
}
