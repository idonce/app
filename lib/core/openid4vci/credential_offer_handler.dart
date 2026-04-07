import 'dart:convert';
import 'dart:developer';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;

import '../config.dart';
import '../credentials/credential_store.dart';
import '../crypto/jwt_builder.dart';
import '../crypto/keypair_service_base.dart';
import '../providers.dart';

const _log = 'idonce.oid4vci';

final credentialOfferHandlerProvider = Provider<CredentialOfferHandler>((ref) {
  return CredentialOfferHandler(ref);
});

class CredentialOfferHandler {
  final Ref _ref;

  CredentialOfferHandler(this._ref);

  /// Requests a credential directly from an issuer (for onboarding).
  Future<String?> processOfferFromIssuer(String issuerUrl) async {
    log('[1] Starting credential offer from issuer: $issuerUrl', name: _log);
    try {
      // 1. Create a credential offer
      final offerResponse = await http.post(
        Uri.parse('$issuerUrl/credential-offer'),
      ).timeout(httpTimeout);
      log('[1] POST $issuerUrl/credential-offer -> ${offerResponse.statusCode} (${offerResponse.body.length} bytes)', name: _log);
      if (offerResponse.statusCode != 201) {
        log('[1] Return null: credential-offer returned ${offerResponse.statusCode}, expected 201', name: _log, level: 800);
        return null;
      }

      final offerData = jsonDecode(offerResponse.body) as Map<String, dynamic>;
      final offerUri = offerData['offer_uri'] as String?;
      if (offerUri == null) {
        log('[1] Return null: offer_uri missing from response', name: _log, level: 800);
        return null;
      }

      log('[1] Got offer URI, delegating to processOffer', name: _log);
      return processOffer(offerUri);
    } catch (e, st) {
      log('[1] Return null: exception in processOfferFromIssuer: $e', name: _log, level: 1000, error: e, stackTrace: st);
      return null;
    }
  }

  /// Processes a credential offer URI — full standard OpenID4VCI flow.
  /// 1. Fetch offer → 2. Fetch metadata → 3. Get token → 4. Build proof → 5. Get credential
  Future<String?> processOffer(String credentialOfferUri) async {
    log('[1] processOffer started: $credentialOfferUri', name: _log);
    try {
      // 1. Fetch credential offer
      final offerResponse = await http.get(Uri.parse(credentialOfferUri)).timeout(httpTimeout);
      log('[1] GET $credentialOfferUri -> ${offerResponse.statusCode} (${offerResponse.body.length} bytes)', name: _log);
      if (offerResponse.statusCode != 200) {
        log('[1] Return null: offer fetch returned ${offerResponse.statusCode}', name: _log, level: 800);
        return null;
      }

      final offer = jsonDecode(offerResponse.body) as Map<String, dynamic>;
      final issuerUrl = offer['credential_issuer'] as String?;
      final configIds = (offer['credential_configuration_ids'] as List?)?.cast<String>() ?? [];
      if (issuerUrl == null || configIds.isEmpty) {
        log('[1] Return null: missing credential_issuer or empty config IDs', name: _log, level: 800);
        return null;
      }
      log('[1] Issuer: $issuerUrl, configIds: $configIds', name: _log);

      // Extract pre-authorized code
      final grants = offer['grants'] as Map<String, dynamic>?;
      final preAuthGrant = grants?['urn:ietf:params:oauth:grant-type:pre-authorized_code'] as Map<String, dynamic>?;
      final preAuthCode = preAuthGrant?['pre-authorized_code'] as String?;
      if (preAuthCode == null) {
        log('[1] Return null: no pre-authorized_code in grants', name: _log, level: 800);
        return null;
      }

      // 2. Fetch issuer metadata
      final metaUrl = '$issuerUrl/.well-known/openid-credential-issuer';
      final metaResponse = await http.get(Uri.parse(metaUrl)).timeout(httpTimeout);
      log('[2] GET $metaUrl -> ${metaResponse.statusCode} (${metaResponse.body.length} bytes)', name: _log);

      String? tokenEndpoint;
      String displayName = configIds.first;
      String credConfigId = configIds.first;

      if (metaResponse.statusCode == 200) {
        final meta = jsonDecode(metaResponse.body) as Map<String, dynamic>;
        // Get token endpoint from authorization server
        final authServers = (meta['authorization_servers'] as List?)?.cast<String>();
        if (authServers != null && authServers.isNotEmpty) {
          // Fetch auth server metadata
          final authMetaUrl = '${authServers.first}/.well-known/oauth-authorization-server';
          final authMeta = await http.get(Uri.parse(authMetaUrl)).timeout(httpTimeout);
          log('[2] GET $authMetaUrl -> ${authMeta.statusCode} (${authMeta.body.length} bytes)', name: _log);
          if (authMeta.statusCode == 200) {
            final am = jsonDecode(authMeta.body) as Map<String, dynamic>;
            tokenEndpoint = am['token_endpoint'] as String?;
          }
        }
        tokenEndpoint ??= '$issuerUrl/token'; // Fallback

        // Get display name
        final configs = meta['credential_configurations_supported'] as Map<String, dynamic>?;
        if (configs != null && configs.containsKey(credConfigId)) {
          final c = configs[credConfigId] as Map<String, dynamic>;
          final display = (c['display'] as List?)?.firstOrNull as Map<String, dynamic>?;
          displayName = display?['name'] as String? ?? credConfigId;
        }
      } else {
        log('[2] Metadata unavailable, using fallback token endpoint', name: _log, level: 800);
        tokenEndpoint = '$issuerUrl/token';
      }
      log('[2] Token endpoint: $tokenEndpoint, displayName: $displayName', name: _log);

      // 3. Exchange pre-authorized code for access token
      final tokenResponse = await http.post(
        Uri.parse(tokenEndpoint!),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({
          'grant_type': 'urn:ietf:params:oauth:grant-type:pre-authorized_code',
          'pre-authorized_code': preAuthCode,
        }),
      ).timeout(httpTimeout);
      log('[3] POST $tokenEndpoint -> ${tokenResponse.statusCode} (${tokenResponse.body.length} bytes)', name: _log);

      if (tokenResponse.statusCode != 200) {
        log('[3] Return null: token request returned ${tokenResponse.statusCode}', name: _log, level: 800);
        return null;
      }
      final tokenData = jsonDecode(tokenResponse.body) as Map<String, dynamic>;
      final accessToken = tokenData['access_token'] as String?;
      final cNonce = tokenData['c_nonce'] as String?;
      if (accessToken == null || cNonce == null) {
        log('[3] Return null: missing access_token or c_nonce in token response', name: _log, level: 800);
        return null;
      }
      log('[3] Token exchange successful, c_nonce received', name: _log);

      // 4. Optional: Submit device attestation
      await _submitAttestation(issuerUrl, accessToken);

      // 5. Build standard OpenID4VCI proof JWT
      log('[5] Building OpenID4VCI proof JWT', name: _log);
      final jwtBuilder = _ref.read(jwtBuilderProvider);
      final proofJWT = await jwtBuilder.buildOpenID4VCIProof(
        credentialIssuer: issuerUrl,
        cNonce: cNonce,
      );
      log('[5] Proof JWT built successfully', name: _log);

      // 6. Request credential
      final credUrl = '$issuerUrl/credential';
      final credResponse = await http.post(
        Uri.parse(credUrl),
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Bearer $accessToken',
        },
        body: jsonEncode({
          'credential_configuration_id': credConfigId,
          'proof': {'proof_type': 'jwt', 'jwt': proofJWT},
        }),
      ).timeout(httpTimeout);
      log('[6] POST $credUrl -> ${credResponse.statusCode} (${credResponse.body.length} bytes)', name: _log);

      if (credResponse.statusCode != 200) {
        log('[6] Return null: credential request returned ${credResponse.statusCode}', name: _log, level: 800);
        return null;
      }
      final credBody = jsonDecode(credResponse.body) as Map<String, dynamic>;
      final credential = credBody['credential'] as String?;
      if (credential == null) {
        log('[6] Return null: credential field missing from response', name: _log, level: 800);
        return null;
      }
      log('[6] Credential received (${credential.length} chars)', name: _log);

      // 7. Determine issuer DID
      String issuerDid = issuerUrl;
      try {
        final didUrl = '$issuerUrl/.well-known/did.json';
        final didResponse = await http.get(Uri.parse(didUrl)).timeout(httpTimeout);
        log('[7] GET $didUrl -> ${didResponse.statusCode} (${didResponse.body.length} bytes)', name: _log);
        if (didResponse.statusCode == 200) {
          final didDoc = jsonDecode(didResponse.body) as Map<String, dynamic>;
          issuerDid = didDoc['id'] as String? ?? issuerUrl;
        }
      } catch (e) {
        log('[7] DID lookup failed (non-critical): $e', name: _log, level: 800);
      }
      log('[7] Issuer DID resolved: $issuerDid', name: _log);

      // 8. Extract claim names and store
      final claims = _extractClaimNames(credential);
      final vct = _extractVCT(credential) ?? credConfigId;
      log('[8] Parsed credential — vct: $vct, claims: $claims, issuer: $issuerDid', name: _log);

      final credStore = _ref.read(credentialStoreProvider);
      await credStore.store(StoredCredential(
        id: 'cred-${DateTime.now().millisecondsSinceEpoch}',
        vct: vct,
        issuer: issuerDid,
        issuedAt: DateTime.now(),
        expiresAt: DateTime.now().add(const Duration(days: 365)),
        rawCredential: credential,
        displayName: displayName,
        claims: claims,
      ));

      log('[8] Credential stored successfully: $displayName', name: _log);
      return displayName;
    } catch (e, st) {
      log('[!] Return null: exception in processOffer: $e', name: _log, level: 1000, error: e, stackTrace: st);
      return null;
    }
  }

  /// Requests a credential using an existing access token (for email verification flow).
  Future<String?> requestCredentialWithToken({
    required String issuerUrl,
    required String accessToken,
    required String cNonce,
    required String credConfigId,
  }) async {
    log('[token] Requesting credential with existing token, config: $credConfigId', name: _log);
    try {
      // Build proof JWT
      final jwtBuilder = _ref.read(jwtBuilderProvider);
      final proofJWT = await jwtBuilder.buildOpenID4VCIProof(
        credentialIssuer: issuerUrl,
        cNonce: cNonce,
      );

      // Request credential
      final credUrl = '$issuerUrl/credential';
      final credResponse = await http.post(
        Uri.parse(credUrl),
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Bearer $accessToken',
        },
        body: jsonEncode({
          'credential_configuration_id': credConfigId,
          'proof': {'proof_type': 'jwt', 'jwt': proofJWT},
        }),
      ).timeout(httpTimeout);
      log('[token] POST $credUrl -> ${credResponse.statusCode} (${credResponse.body.length} bytes)', name: _log);

      if (credResponse.statusCode != 200) {
        log('[token] Return null: credential request returned ${credResponse.statusCode}: ${credResponse.body}', name: _log, level: 800);
        return null;
      }
      final credBody = jsonDecode(credResponse.body) as Map<String, dynamic>;
      final credential = credBody['credential'] as String?;
      if (credential == null) {
        log('[token] Return null: credential field missing', name: _log, level: 800);
        return null;
      }

      // Resolve issuer DID
      String issuerDid = issuerUrl;
      try {
        final didResponse = await http.get(Uri.parse('$issuerUrl/.well-known/did.json')).timeout(httpTimeout);
        if (didResponse.statusCode == 200) {
          final didDoc = jsonDecode(didResponse.body) as Map<String, dynamic>;
          issuerDid = didDoc['id'] as String? ?? issuerUrl;
        }
      } catch (e) {
        log('[token] DID lookup failed (non-critical): $e', name: _log, level: 800);
      }

      // Extract and store
      final claims = _extractClaimNames(credential);
      final vct = _extractVCT(credential) ?? credConfigId;

      // Get display name from metadata
      String displayName = credConfigId;
      try {
        final metaResponse = await http.get(Uri.parse('$issuerUrl/.well-known/openid-credential-issuer')).timeout(httpTimeout);
        if (metaResponse.statusCode == 200) {
          final meta = jsonDecode(metaResponse.body) as Map<String, dynamic>;
          final configs = meta['credential_configurations_supported'] as Map<String, dynamic>?;
          if (configs != null && configs.containsKey(credConfigId)) {
            final display = ((configs[credConfigId] as Map<String, dynamic>)['display'] as List?)?.firstOrNull as Map<String, dynamic>?;
            displayName = display?['name'] as String? ?? credConfigId;
          }
        }
      } catch (_) {}

      final credStore = _ref.read(credentialStoreProvider);
      await credStore.store(StoredCredential(
        id: 'cred-${DateTime.now().millisecondsSinceEpoch}',
        vct: vct,
        issuer: issuerDid,
        issuedAt: DateTime.now(),
        expiresAt: DateTime.now().add(const Duration(days: 365)),
        rawCredential: credential,
        displayName: displayName,
        claims: claims,
      ));

      log('[token] Credential stored: $displayName (vct: $vct, claims: $claims)', name: _log);
      return displayName;
    } catch (e, st) {
      log('[token] Exception in requestCredentialWithToken: $e', name: _log, level: 1000, error: e, stackTrace: st);
      return null;
    }
  }

  /// Submits device attestation to the issuer (optional, best-effort).
  Future<void> _submitAttestation(String issuerUrl, String accessToken) async {
    log('[4] Attestation submission attempt for $issuerUrl', name: _log);
    try {
      final attestation = _ref.read(attestationServiceProvider);
      final isSupported = await attestation.isSupported();
      if (!isSupported) {
        log('[4] Attestation not supported on this device, skipping', name: _log);
        return;
      }

      final attData = await attestation.getAttestation('attestation');
      final attUrl = '$issuerUrl/attestation';
      final attResponse = await http.post(
        Uri.parse(attUrl),
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Bearer $accessToken',
        },
        body: jsonEncode(attData),
      ).timeout(httpTimeout);
      log('[4] POST $attUrl -> ${attResponse.statusCode} (${attResponse.body.length} bytes)', name: _log);
    } catch (e) {
      // Best-effort — credential will still be issued without attestation
      log('[4] Attestation failed (non-critical): $e', name: _log, level: 800);
    }
  }

  String? _extractVCT(String credential) {
    try {
      final parts = credential.split('~').first.split('.');
      if (parts.length == 3) {
        final payload = jsonDecode(utf8.decode(base64Url.decode(base64Url.normalize(parts[1]))));
        return payload['vct'] as String?;
      }
    } catch (e) {
      log('Failed to extract vct: $e', name: _log, level: 800);
    }
    return null;
  }

  List<String> _extractClaimNames(String credential) {
    final claims = <String>[];
    try {
      final trimmed = credential.endsWith('~') ? credential.substring(0, credential.length - 1) : credential;
      final parts = trimmed.split('~');
      for (var i = 1; i < parts.length; i++) {
        final d = parts[i];
        if (d.isEmpty) continue;
        final bytes = base64Url.decode(base64Url.normalize(d));
        final arr = jsonDecode(utf8.decode(bytes)) as List;
        if (arr.length == 3 && arr[1] is String) claims.add(arr[1] as String);
      }
    } catch (e) {
      log('Failed to extract claim names: $e', name: _log, level: 800);
    }
    return claims;
  }
}
