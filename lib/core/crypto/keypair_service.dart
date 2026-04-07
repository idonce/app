import 'dart:convert';
import 'dart:developer';

import 'package:crypto/crypto.dart' as crypto_lib;
import 'package:flutter/services.dart';

import 'keypair_service_base.dart';

class KeypairService implements KeypairServiceBase {
  static const _channel = MethodChannel('io.idonce/crypto');
  static const _logName = 'idonce.crypto.keypair';

  @override
  Future<Map<String, String>> generateKeypair() async {
    log('generateKeypair: starting', name: _logName);
    final result =
        await _channel.invokeMapMethod<String, String>('generateKeypair');
    if (result == null) throw Exception('Failed to generate keypair');
    log('generateKeypair: success', name: _logName);
    return result;
  }

  @override
  Future<String> getPublicKeyPem() async {
    log('getPublicKeyPem: retrieving public key', name: _logName);
    final result = await _channel.invokeMethod<String>('getPublicKey');
    if (result == null) throw Exception('No public key found');
    log('getPublicKeyPem: retrieved (length=${result.length})', name: _logName);
    return result;
  }

  @override
  Future<String> getPublicKeyId() async {
    log('getPublicKeyId: computing', name: _logName);
    final publicKey = await getPublicKeyPem();
    final bytes = utf8.encode(publicKey);
    final digest = crypto_lib.sha256.convert(bytes);
    final id = digest.toString();
    log('getPublicKeyId: $id', name: _logName);
    return id;
  }

  @override
  Future<Uint8List> sign(Uint8List data) async {
    log('sign: signing data (length=${data.length})', name: _logName);
    final result =
        await _channel.invokeMethod<Uint8List>('sign', {'data': data});
    if (result == null) throw Exception('Signing failed');
    log('sign: success (signature length=${result.length})', name: _logName);
    return result;
  }

  @override
  Future<bool> hasKeypair() async {
    log('hasKeypair: checking', name: _logName);
    final result = await _channel.invokeMethod<bool>('hasKeypair');
    final has = result ?? false;
    log('hasKeypair: $has', name: _logName);
    return has;
  }

  @override
  Future<Map<String, dynamic>> exportKeyData() async {
    log('exportKeyData: exporting public key metadata', name: _logName);
    // Native Secure Enclave keys cannot be exported.
    // We export only the public key for identity verification.
    final data = {
      'type': 'native',
      'publicKey': await getPublicKeyPem(),
      'publicKeyId': await getPublicKeyId(),
      'exportable': false,
    };
    log('exportKeyData: success (type=native, exportable=false)', name: _logName);
    return data;
  }

  @override
  Future<void> importKeyData(Map<String, dynamic> data) async {
    log('importKeyData: attempted — not supported on native', name: _logName);
    throw UnsupportedError(
      'Native Secure Enclave keys cannot be imported. '
      'Create a new identity on this device instead.',
    );
  }
}
