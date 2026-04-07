import 'dart:convert';
import 'dart:developer';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import '../crypto/keypair_service_base.dart';

class IdentityStorage implements IdentityStorageBase {
  final _storage = const FlutterSecureStorage();

  static const _keyPublicKeyId = 'public_key_id';
  static const _keyCreatedAt = 'created_at';
  static const _keyHistory = 'verification_history';
  static const _keyAuditLog = 'audit_log';
  static const _keyPermissions = 'permissions';

  @override
  Future<bool> hasIdentity() async {
    final id = await _storage.read(key: _keyPublicKeyId);
    final result = id != null;
    log('hasIdentity: $result', name: 'idonce.storage');
    return result;
  }

  @override
  Future<void> saveIdentity({
    required String publicKeyId,
  }) async {
    log('saveIdentity: publicKeyId=$publicKeyId', name: 'idonce.storage');
    await _storage.write(key: _keyPublicKeyId, value: publicKeyId);
    await _storage.write(
      key: _keyCreatedAt,
      value: DateTime.now().toIso8601String(),
    );
    log('saveIdentity: completed', name: 'idonce.storage');
  }

  @override
  Future<String?> getPublicKeyId() async {
    final result = await _storage.read(key: _keyPublicKeyId);
    log('getPublicKeyId: ${result != null ? result : 'null'}', name: 'idonce.storage');
    return result;
  }

  @override
  Future<String?> getCreatedAt() async {
    final result = await _storage.read(key: _keyCreatedAt);
    log('getCreatedAt: ${result != null ? result : 'null'}', name: 'idonce.storage');
    return result;
  }

  @override
  Future<void> addVerificationEntry({
    required String platform,
    required String nonce,
  }) async {
    log('addVerificationEntry: platform=$platform, nonce=$nonce', name: 'idonce.storage');
    final history = await getVerificationHistory();
    history.add({
      'platform': platform,
      'nonce': nonce,
      'timestamp': DateTime.now().toIso8601String(),
    });
    // Keep last 100 entries
    if (history.length > 100) {
      history.removeRange(0, history.length - 100);
    }
    await _storage.write(key: _keyHistory, value: jsonEncode(history));
    log('addVerificationEntry: stored, total=${history.length}', name: 'idonce.storage');
  }

  @override
  Future<List<Map<String, dynamic>>> getVerificationHistory() async {
    final raw = await _storage.read(key: _keyHistory);
    if (raw == null) {
      log('getVerificationHistory: count=0', name: 'idonce.storage');
      return [];
    }
    final list = jsonDecode(raw) as List;
    log('getVerificationHistory: count=${list.length}', name: 'idonce.storage');
    return list.cast<Map<String, dynamic>>();
  }

  @override
  Future<void> addAuditEntry({
    required String verificationId,
    required String platform,
    required String nonce,
    required List<String> claimsShared,
    required bool succeeded,
  }) async {
    log('addAuditEntry: verificationId=$verificationId, platform=$platform, succeeded=$succeeded', name: 'idonce.storage');
    final auditLog = await getAuditLog();
    auditLog.add({
      'verification_id': verificationId,
      'platform': platform,
      'nonce': nonce,
      'claims_shared': claimsShared,
      'succeeded': succeeded,
      'timestamp': DateTime.now().toIso8601String(),
    });
    if (auditLog.length > 200) {
      auditLog.removeRange(0, auditLog.length - 200);
    }
    await _storage.write(key: _keyAuditLog, value: jsonEncode(auditLog));
    log('addAuditEntry: stored, total=${auditLog.length}', name: 'idonce.storage');
  }

  @override
  Future<List<Map<String, dynamic>>> getAuditLog() async {
    final raw = await _storage.read(key: _keyAuditLog);
    if (raw == null) {
      log('getAuditLog: count=0', name: 'idonce.storage');
      return [];
    }
    final list = jsonDecode(raw) as List;
    log('getAuditLog: count=${list.length}', name: 'idonce.storage');
    return list.cast<Map<String, dynamic>>();
  }

  @override
  Future<void> addPermission({
    required String id,
    required String platform,
    required List<String> claims,
    DateTime? expiresAt,
  }) async {
    log('addPermission: id=$id, platform=$platform, claims=$claims', name: 'idonce.storage');
    final permissions = await getPermissions();
    permissions.add({
      'id': id,
      'platform': platform,
      'claims': claims,
      'granted_at': DateTime.now().toIso8601String(),
      'expires_at': expiresAt?.toIso8601String(),
      'revoked': false,
    });
    await _storage.write(key: _keyPermissions, value: jsonEncode(permissions));
    log('addPermission: stored, total=${permissions.length}', name: 'idonce.storage');
  }

  @override
  Future<List<Map<String, dynamic>>> getPermissions() async {
    final raw = await _storage.read(key: _keyPermissions);
    if (raw == null) {
      log('getPermissions: count=0', name: 'idonce.storage');
      return [];
    }
    final list = jsonDecode(raw) as List;
    log('getPermissions: count=${list.length}', name: 'idonce.storage');
    return list.cast<Map<String, dynamic>>();
  }

  @override
  Future<void> revokePermission(String id) async {
    log('revokePermission: id=$id', name: 'idonce.storage');
    final permissions = await getPermissions();
    for (final p in permissions) {
      if (p['id'] == id) {
        p['revoked'] = true;
      }
    }
    await _storage.write(key: _keyPermissions, value: jsonEncode(permissions));
    log('revokePermission: completed for id=$id', name: 'idonce.storage');
  }

  @override
  Future<void> clearAll() async {
    log('clearAll: CLEARING ALL IDENTITY DATA', name: 'idonce.storage');
    await _storage.deleteAll();
    log('clearAll: completed', name: 'idonce.storage');
  }
}
