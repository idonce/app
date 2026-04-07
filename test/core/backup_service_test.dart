import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:idonce_app/core/crypto/keypair_service_base.dart';
import 'package:idonce_app/core/recovery/backup_service.dart';

// In-memory test implementations
class _TestKeypairService implements KeypairServiceBase {
  Map<String, dynamic>? _storedKeyData;

  @override
  Future<Map<String, String>> generateKeypair() async => {'status': 'ok'};
  @override
  Future<String> getPublicKeyPem() async => 'test-public-key';
  @override
  Future<String> getPublicKeyId() async => 'test-key-id';
  @override
  Future<Uint8List> sign(Uint8List data) async => Uint8List(64);
  @override
  Future<bool> hasKeypair() async => _storedKeyData != null;

  @override
  Future<Map<String, dynamic>> exportKeyData() async {
    return {
      'type': 'web',
      'privateKeyD': 'abc123',
      'publicKeyX': 'def456',
      'publicKeyY': '789ghi',
      'exportable': true,
    };
  }

  @override
  Future<void> importKeyData(Map<String, dynamic> data) async {
    _storedKeyData = data;
  }
}

class _TestStorage implements IdentityStorageBase {
  final Map<String, String> _store = {};
  String? _publicKeyId;

  @override
  Future<bool> hasIdentity() async => _publicKeyId != null;
  @override
  Future<void> saveIdentity({required String publicKeyId}) async {
    _publicKeyId = publicKeyId;
  }
  @override
  Future<String?> getPublicKeyId() async => _publicKeyId;
  @override
  Future<String?> getCreatedAt() async => '2026-03-18T00:00:00.000';
  @override
  Future<void> addVerificationEntry({required String platform, required String nonce}) async {}
  @override
  Future<List<Map<String, dynamic>>> getVerificationHistory() async => [];
  @override
  Future<void> addAuditEntry({
    required String verificationId, required String platform,
    required String nonce, required List<String> claimsShared, required bool succeeded,
  }) async {}
  @override
  Future<List<Map<String, dynamic>>> getAuditLog() async => [];
  @override
  Future<void> addPermission({
    required String id, required String platform,
    required List<String> claims, DateTime? expiresAt,
  }) async {}
  @override
  Future<List<Map<String, dynamic>>> getPermissions() async => [];
  @override
  Future<void> revokePermission(String id) async {}
  @override
  Future<void> clearAll() async {
    _publicKeyId = null;
    _store.clear();
  }
}

void main() {
  test('backup creates encrypted data and restore decrypts it', () async {
    final keypair = _TestKeypairService();
    final storage = _TestStorage();
    await storage.saveIdentity(publicKeyId: 'original-key-id');

    final backup = BackupService(keypair, storage);

    // Create backup
    final encrypted = await backup.createBackup('my-passphrase');
    expect(encrypted, isNotNull);
    expect(encrypted!.isNotEmpty, isTrue);

    // Encrypted data should be base64
    expect(() => base64.decode(encrypted), returnsNormally);

    // Restore on fresh storage
    final keypair2 = _TestKeypairService();
    final storage2 = _TestStorage();
    final backup2 = BackupService(keypair2, storage2);

    await backup2.restoreBackup(encrypted, 'my-passphrase');

    // Key data should have been imported
    expect(keypair2._storedKeyData, isNotNull);
    expect(keypair2._storedKeyData!['privateKeyD'], equals('abc123'));

    // Identity should be restored
    expect(await storage2.getPublicKeyId(), equals('original-key-id'));
  });

  test('wrong passphrase fails to decrypt', () async {
    final keypair = _TestKeypairService();
    final storage = _TestStorage();
    await storage.saveIdentity(publicKeyId: 'test-id');

    final backup = BackupService(keypair, storage);
    final encrypted = await backup.createBackup('correct-pass');

    final backup2 = BackupService(_TestKeypairService(), _TestStorage());

    expect(
      () => backup2.restoreBackup(encrypted!, 'wrong-pass'),
      throwsA(isA<Exception>()),
    );
  });

  test('invalid backup data throws', () async {
    final backup = BackupService(_TestKeypairService(), _TestStorage());

    expect(
      () => backup.restoreBackup('not-valid-base64!!!', 'pass'),
      throwsA(isA<Exception>()),
    );
  });
}
