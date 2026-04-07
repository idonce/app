import 'dart:convert';
import 'dart:developer';
import 'dart:math' hide log;
import 'dart:typed_data';

import 'package:crypto/crypto.dart' as crypto_lib;
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:pointycastle/export.dart';

import 'keypair_service_base.dart';

class WebKeypairService implements KeypairServiceBase {
  static const _storage = FlutterSecureStorage();
  static const _storageKey = 'web_keypair_v1';
  static const _logName = 'idonce.crypto.keypair.web';

  ECPrivateKey? _privateKey;
  ECPublicKey? _publicKey;

  @override
  Future<Map<String, String>> generateKeypair() async {
    log('generateKeypair: starting', name: _logName);
    final keyGen = ECKeyGenerator()
      ..init(ParametersWithRandom(
        ECKeyGeneratorParameters(ECDomainParameters('prime256v1')),
        _secureRandom(),
      ));

    final pair = keyGen.generateKeyPair();
    _privateKey = pair.privateKey as ECPrivateKey;
    _publicKey = pair.publicKey as ECPublicKey;

    // Persist to secure storage
    await _persist();

    log('generateKeypair: success', name: _logName);
    return {'status': 'ok'};
  }

  @override
  Future<String> getPublicKeyPem() async {
    log('getPublicKeyPem: retrieving public key', name: _logName);
    await _ensureLoaded();
    if (_publicKey == null) throw Exception('No keypair generated');
    final result = base64.encode(_publicKeyBytes());
    log('getPublicKeyPem: retrieved (length=${result.length})', name: _logName);
    return result;
  }

  @override
  Future<String> getPublicKeyId() async {
    log('getPublicKeyId: computing', name: _logName);
    await _ensureLoaded();
    if (_publicKey == null) throw Exception('No keypair generated');
    final digest = crypto_lib.sha256.convert(_publicKeyBytes());
    final id = digest.toString();
    log('getPublicKeyId: $id', name: _logName);
    return id;
  }

  @override
  Future<Uint8List> sign(Uint8List data) async {
    log('sign: signing data (length=${data.length})', name: _logName);
    await _ensureLoaded();
    if (_privateKey == null) throw Exception('No keypair generated');

    final signer = ECDSASigner(SHA256Digest(), HMac(SHA256Digest(), 64))
      ..init(true, PrivateKeyParameter<ECPrivateKey>(_privateKey!));

    final sig = signer.generateSignature(data) as ECSignature;

    // Raw r||s format (32 bytes each, zero-padded for P-256)
    final result = Uint8List(64);
    result.setRange(0, 32, _bigIntToBytes(sig.r, 32));
    result.setRange(32, 64, _bigIntToBytes(sig.s, 32));
    log('sign: success (signature length=${result.length})', name: _logName);
    return result;
  }

  @override
  Future<bool> hasKeypair() async {
    log('hasKeypair: checking', name: _logName);
    if (_privateKey != null) {
      log('hasKeypair: true (in memory)', name: _logName);
      return true;
    }
    // Try loading from storage
    await _ensureLoaded();
    final has = _privateKey != null;
    log('hasKeypair: $has', name: _logName);
    return has;
  }

  @override
  Future<Map<String, dynamic>> exportKeyData() async {
    log('exportKeyData: exporting web key data', name: _logName);
    await _ensureLoaded();
    if (_privateKey == null || _publicKey == null) {
      throw Exception('No keypair to export');
    }
    log('exportKeyData: success (type=web, exportable=true)', name: _logName);
    return {
      'type': 'web',
      'privateKeyD': _privateKey!.d!.toRadixString(16),
      'publicKeyX': _publicKey!.Q!.x!.toBigInteger()!.toRadixString(16),
      'publicKeyY': _publicKey!.Q!.y!.toBigInteger()!.toRadixString(16),
      'exportable': true,
    };
  }

  @override
  Future<void> importKeyData(Map<String, dynamic> data) async {
    log('importKeyData: importing web key data', name: _logName);
    final curve = ECDomainParameters('prime256v1');
    final d = BigInt.parse(data['privateKeyD'] as String, radix: 16);
    final x = BigInt.parse(data['publicKeyX'] as String, radix: 16);
    final y = BigInt.parse(data['publicKeyY'] as String, radix: 16);
    _privateKey = ECPrivateKey(d, curve);
    _publicKey = ECPublicKey(curve.curve.createPoint(x, y), curve);
    await _persist();
    log('importKeyData: success', name: _logName);
  }

  // --- Persistence ---

  /// Loads keypair from secure storage if not already in memory.
  Future<void> _ensureLoaded() async {
    if (_privateKey != null) return;
    try {
      final raw = await _storage.read(key: _storageKey);
      if (raw == null) return;
      final data = jsonDecode(raw) as Map<String, dynamic>;
      await importKeyData(data);
    } catch (e) {
      log('_ensureLoaded: corrupt storage, will regenerate — $e', name: _logName);
    }
  }

  /// Persists the current keypair to secure storage.
  Future<void> _persist() async {
    if (_privateKey == null || _publicKey == null) return;
    try {
      final data = {
        'privateKeyD': _privateKey!.d!.toRadixString(16),
        'publicKeyX': _publicKey!.Q!.x!.toBigInteger()!.toRadixString(16),
        'publicKeyY': _publicKey!.Q!.y!.toBigInteger()!.toRadixString(16),
      };
      await _storage.write(key: _storageKey, value: jsonEncode(data));
    } catch (e) {
      log('_persist: best-effort persistence failed — $e', name: _logName);
    }
  }

  // --- Utility ---

  Uint8List _publicKeyBytes() {
    final q = _publicKey!.Q!;
    final x = _bigIntToBytes(q.x!.toBigInteger()!, 32);
    final y = _bigIntToBytes(q.y!.toBigInteger()!, 32);
    final result = Uint8List(65);
    result[0] = 0x04;
    result.setRange(1, 33, x);
    result.setRange(33, 65, y);
    return result;
  }

  static Uint8List _bigIntToBytes(BigInt value, int length) {
    final hex = value.toRadixString(16);
    final padded = hex.length.isOdd ? '0$hex' : hex;
    final bytes = Uint8List(padded.length ~/ 2);
    for (var i = 0; i < padded.length; i += 2) {
      bytes[i ~/ 2] = int.parse(padded.substring(i, i + 2), radix: 16);
    }
    if (bytes.length >= length) {
      return bytes.sublist(bytes.length - length);
    }
    final result = Uint8List(length);
    result.setRange(length - bytes.length, length, bytes);
    return result;
  }

  static FortunaRandom _secureRandom() {
    final secureRandom = FortunaRandom();
    final random = Random.secure();
    final seeds = List<int>.generate(32, (_) => random.nextInt(256));
    secureRandom.seed(KeyParameter(Uint8List.fromList(seeds)));
    return secureRandom;
  }
}

// Alias for conditional import compatibility
typedef KeypairService = WebKeypairService;
