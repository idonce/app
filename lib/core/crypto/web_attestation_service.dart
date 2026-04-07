import 'dart:developer';

import 'keypair_service_base.dart';

class WebAttestationService implements AttestationServiceBase {
  static const _logName = 'idonce.crypto.attestation.web';

  @override
  Future<Map<String, dynamic>> getAttestation(String challenge) async {
    log('getAttestation: returning web stub', name: _logName);
    return {'platform': 'web'};
  }

  @override
  Future<bool> isSupported() async {
    log('isSupported: web attestation not supported, returning false', name: _logName);
    return false;
  }
}

// Alias for conditional import compatibility
typedef AttestationService = WebAttestationService;
