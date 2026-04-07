import 'dart:convert';
import 'dart:developer';
import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'keypair_service_base.dart';
import '../providers.dart';

final jwtBuilderProvider = Provider<JwtBuilder>((ref) {
  return JwtBuilder(keypairService: ref.read(keypairServiceProvider));
});

class JwtBuilder {
  static const _logName = 'idonce.crypto.jwt';

  final KeypairServiceBase keypairService;

  JwtBuilder({required this.keypairService});

  /// Builds a standard OpenID4VCI proof JWT.
  /// Header: {"alg":"ES256","typ":"openid4vci-proof+jwt","jwk":{...}}
  /// Payload: {"aud":"<issuer>","iat":<now>,"nonce":"<c_nonce>"}
  Future<String> buildOpenID4VCIProof({
    required String credentialIssuer,
    required String cNonce,
  }) async {
    log('buildOpenID4VCIProof: audience=$credentialIssuer, nonce=${cNonce.substring(0, (cNonce.length > 8 ? 8 : cNonce.length))}...', name: _logName);
    final publicKeyPem = await keypairService.getPublicKeyPem();
    final now = DateTime.now().millisecondsSinceEpoch ~/ 1000;
    final jwk = _pemToJwk(publicKeyPem);

    final header = {
      'alg': 'ES256',
      'typ': 'openid4vci-proof+jwt',
      'jwk': jwk,
    };

    final payload = {
      'aud': credentialIssuer,
      'iat': now,
      'nonce': cNonce,
    };

    final jwt = await _signJWT(header, payload);
    log('buildOpenID4VCIProof: JWT built successfully', name: _logName);
    return jwt;
  }

  /// Builds a legacy idonce proof token (kept for backward compatibility).
  Future<String> buildProofToken({
    required String nonce,
    required String platform,
    List<String> claims = const ['biometric_confirmed'],
  }) async {
    log('buildProofToken: audience=$platform, nonce=${nonce.substring(0, (nonce.length > 8 ? 8 : nonce.length))}..., claims=$claims', name: _logName);
    final publicKeyId = await keypairService.getPublicKeyId();
    final publicKeyPem = await keypairService.getPublicKeyPem();
    final now = DateTime.now().millisecondsSinceEpoch ~/ 1000;
    final jwk = _pemToJwk(publicKeyPem);

    final header = {
      'alg': 'ES256',
      'typ': 'openid4vci-proof+jwt',
      'kid': publicKeyId,
      'jwk': jwk,
    };

    final payload = {
      'sub': publicKeyId,
      'aud': platform,
      'nonce': nonce,
      'iat': now,
      'exp': now + 300,
    };

    final jwt = await _signJWT(header, payload);
    log('buildProofToken: JWT built successfully', name: _logName);
    return jwt;
  }

  Future<String> _signJWT(Map<String, dynamic> header, Map<String, dynamic> payload) async {
    log('_signJWT: signing JWT', name: _logName);
    final headerB64 = _b64Encode(jsonEncode(header));
    final payloadB64 = _b64Encode(jsonEncode(payload));
    final signingInput = '$headerB64.$payloadB64';

    final signature = await keypairService.sign(
      Uint8List.fromList(utf8.encode(signingInput)),
    );

    final signatureB64 = base64Url.encode(signature).replaceAll('=', '');
    return '$signingInput.$signatureB64';
  }

  String _b64Encode(String input) {
    return base64Url.encode(utf8.encode(input)).replaceAll('=', '');
  }

  Map<String, String> _pemToJwk(String pem) {
    try {
      final keyBytes = base64.decode(pem);
      if (keyBytes.length == 65 && keyBytes[0] == 0x04) {
        return {
          'kty': 'EC',
          'crv': 'P-256',
          'x': base64Url.encode(keyBytes.sublist(1, 33)).replaceAll('=', ''),
          'y': base64Url.encode(keyBytes.sublist(33, 65)).replaceAll('=', ''),
        };
      }
    } catch (e) {
      log('_pemToJwk: failed to parse PEM — $e', name: _logName);
    }
    return {'kty': 'EC', 'crv': 'P-256', 'x': '', 'y': '', 'pem': pem};
  }
}
