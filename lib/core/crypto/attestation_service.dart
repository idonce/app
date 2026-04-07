import 'dart:developer';
import 'dart:io';

import 'package:flutter/services.dart';

import 'keypair_service_base.dart';

class AttestationService implements AttestationServiceBase {
  static const _channel = MethodChannel('io.idonce/attestation');
  static const _logName = 'idonce.crypto.attestation';

  @override
  Future<Map<String, dynamic>> getAttestation(String challenge) async {
    if (Platform.isIOS) {
      log('getAttestation: platform=iOS', name: _logName);
      return _getIosAttestation(challenge);
    } else if (Platform.isAndroid) {
      log('getAttestation: platform=Android', name: _logName);
      return _getAndroidAttestation(challenge);
    }
    log('getAttestation: unsupported platform', name: _logName);
    throw UnsupportedError('Platform not supported');
  }

  Future<Map<String, dynamic>> _getIosAttestation(String challenge) async {
    log('_getIosAttestation: calling attestIos', name: _logName);
    final result = await _channel.invokeMapMethod<String, dynamic>(
      'attestIos',
      {'challenge': challenge},
    );
    log('_getIosAttestation: received result', name: _logName);
    return {
      'platform': 'ios',
      'attestation_object': result?['attestation'] ?? '',
      'key_id': result?['keyId'] ?? '',
    };
  }

  Future<Map<String, dynamic>> _getAndroidAttestation(String challenge) async {
    log('_getAndroidAttestation: calling attestAndroid', name: _logName);
    final result = await _channel.invokeMapMethod<String, dynamic>(
      'attestAndroid',
      {'challenge': challenge},
    );
    log('_getAndroidAttestation: received result', name: _logName);
    return {
      'platform': 'android',
      'integrity_token': result?['token'] ?? '',
    };
  }

  @override
  Future<bool> isSupported() async {
    log('isSupported: checking', name: _logName);
    try {
      final result = await _channel.invokeMethod<bool>('isSupported');
      final supported = result ?? false;
      log('isSupported: $supported', name: _logName);
      return supported;
    } catch (e) {
      log('isSupported: error — $e', name: _logName);
      return false;
    }
  }
}
