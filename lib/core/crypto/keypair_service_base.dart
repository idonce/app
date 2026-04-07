import 'dart:typed_data';

abstract class KeypairServiceBase {
  Future<Map<String, String>> generateKeypair();
  Future<String> getPublicKeyPem();
  Future<String> getPublicKeyId();
  Future<Uint8List> sign(Uint8List data);
  Future<bool> hasKeypair();
  Future<Map<String, dynamic>> exportKeyData();
  Future<void> importKeyData(Map<String, dynamic> data);
}

abstract class AttestationServiceBase {
  Future<Map<String, dynamic>> getAttestation(String challenge);
  Future<bool> isSupported();
}

abstract class IdentityStorageBase {
  Future<bool> hasIdentity();
  Future<void> saveIdentity({required String publicKeyId});
  Future<String?> getPublicKeyId();
  Future<String?> getCreatedAt();
  Future<void> addVerificationEntry({
    required String platform,
    required String nonce,
  });
  Future<List<Map<String, dynamic>>> getVerificationHistory();
  Future<void> addAuditEntry({
    required String verificationId,
    required String platform,
    required String nonce,
    required List<String> claimsShared,
    required bool succeeded,
  });
  Future<List<Map<String, dynamic>>> getAuditLog();
  Future<void> addPermission({
    required String id,
    required String platform,
    required List<String> claims,
    DateTime? expiresAt,
  });
  Future<List<Map<String, dynamic>>> getPermissions();
  Future<void> revokePermission(String id);
  Future<void> clearAll();
}
