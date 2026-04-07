import 'dart:convert';
import 'dart:developer';
import 'dart:math' hide log;
import 'dart:typed_data';

import 'package:pointycastle/export.dart';

import '../crypto/keypair_service_base.dart';

class BackupService {
  final KeypairServiceBase _keypairService;
  final IdentityStorageBase _storage;

  BackupService(this._keypairService, this._storage);

  /// Creates an encrypted backup of the identity.
  /// Returns a base64-encoded encrypted bundle.
  Future<String?> createBackup(String passphrase) async {
    log('createBackup: starting backup creation', name: 'idonce.backup');
    final keyData = await _keypairService.exportKeyData();
    if (keyData['exportable'] != true) {
      log('createBackup: aborted, keys are not exportable', name: 'idonce.backup');
      return null; // Native keys can't be exported
    }

    final identityData = {
      'keyData': keyData,
      'publicKeyId': await _storage.getPublicKeyId(),
      'createdAt': await _storage.getCreatedAt(),
      'permissions': await _storage.getPermissions(),
      'backupTimestamp': DateTime.now().toIso8601String(),
      'version': 1,
    };

    final plaintext = utf8.encode(jsonEncode(identityData));
    final result = _encrypt(Uint8List.fromList(plaintext), passphrase);
    log('createBackup: completed, bundle length=${result.length}', name: 'idonce.backup');
    return result;
  }

  /// Restores an identity from an encrypted backup.
  Future<void> restoreBackup(String encryptedBundle, String passphrase) async {
    log('restoreBackup: starting restore, bundle length=${encryptedBundle.length}', name: 'idonce.backup');
    final plaintext = _decrypt(encryptedBundle, passphrase);
    final data = jsonDecode(utf8.decode(plaintext)) as Map<String, dynamic>;

    final version = data['version'] as int?;
    if (version != 1) {
      log('restoreBackup: failed, unsupported version=$version', name: 'idonce.backup');
      throw Exception('Unsupported backup version');
    }

    final keyData = data['keyData'] as Map<String, dynamic>;
    await _keypairService.importKeyData(keyData);

    final publicKeyId = data['publicKeyId'] as String?;
    if (publicKeyId != null) {
      await _storage.clearAll();
      await _storage.saveIdentity(publicKeyId: publicKeyId);
    }
    log('restoreBackup: completed successfully', name: 'idonce.backup');
  }

  String _encrypt(Uint8List plaintext, String passphrase) {
    final salt = _randomBytes(16);
    final key = _deriveKey(passphrase, salt);
    final iv = _randomBytes(12);

    final cipher = GCMBlockCipher(AESEngine())
      ..init(true, AEADParameters(KeyParameter(key), 128, iv, Uint8List(0)));

    final buf = Uint8List(cipher.getOutputSize(plaintext.length));
    var off = cipher.processBytes(plaintext, 0, plaintext.length, buf, 0);
    off += cipher.doFinal(buf, off);
    final ciphertext = buf.sublist(0, off);

    // Format: salt(16) + iv(12) + ciphertext (includes GCM auth tag)
    final bundle = Uint8List(16 + 12 + ciphertext.length);
    bundle.setRange(0, 16, salt);
    bundle.setRange(16, 28, iv);
    bundle.setRange(28, bundle.length, ciphertext);

    return base64.encode(bundle);
  }

  Uint8List _decrypt(String encoded, String passphrase) {
    final bundle = base64.decode(encoded);
    if (bundle.length < 45) throw Exception('Invalid backup data');

    final salt = Uint8List.fromList(bundle.sublist(0, 16));
    final iv = Uint8List.fromList(bundle.sublist(16, 28));
    final ciphertext = Uint8List.fromList(bundle.sublist(28));
    final key = _deriveKey(passphrase, salt);

    final cipher = GCMBlockCipher(AESEngine())
      ..init(false, AEADParameters(KeyParameter(key), 128, iv, Uint8List(0)));

    final plaintext = Uint8List(cipher.getOutputSize(ciphertext.length));
    var off = cipher.processBytes(ciphertext, 0, ciphertext.length, plaintext, 0);
    off += cipher.doFinal(plaintext, off);

    return plaintext.sublist(0, off);
  }

  Uint8List _deriveKey(String passphrase, Uint8List salt) {
    final derivator = PBKDF2KeyDerivator(HMac(SHA256Digest(), 64))
      ..init(Pbkdf2Parameters(salt, 10000, 32));
    return derivator.process(Uint8List.fromList(utf8.encode(passphrase)));
  }

  Uint8List _randomBytes(int length) {
    final rng = Random.secure();
    return Uint8List.fromList(
        List.generate(length, (_) => rng.nextInt(256)));
  }
}
