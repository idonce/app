import 'dart:convert';
import 'dart:developer';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

final credentialStoreProvider = Provider<CredentialStore>((ref) {
  return CredentialStore();
});

/// Stores SD-JWT-VC credentials in secure storage.
class CredentialStore {
  static const _storage = FlutterSecureStorage();
  static const _key = 'credentials_v1';

  Future<List<StoredCredential>> getAll() async {
    final raw = await _storage.read(key: _key);
    if (raw == null) {
      log('getAll: count=0', name: 'idonce.credentials');
      return [];
    }
    final list = jsonDecode(raw) as List;
    final result = list.map((e) => StoredCredential.fromJson(e)).toList();
    log('getAll: count=${result.length}', name: 'idonce.credentials');
    return result;
  }

  Future<void> store(StoredCredential credential) async {
    log('store: id=${credential.id}, vct=${credential.vct}, issuer=${credential.issuer}', name: 'idonce.credentials');
    final all = await getAll();
    all.removeWhere(
      (c) => c.vct == credential.vct && c.issuer == credential.issuer,
    );
    all.add(credential);
    await _storage.write(
      key: _key,
      value: jsonEncode(all.map((c) => c.toJson()).toList()),
    );
    log('store: completed, total=${all.length}', name: 'idonce.credentials');
  }

  Future<StoredCredential?> findByVCT(String vct) async {
    log('findByVCT: vct=$vct', name: 'idonce.credentials');
    final all = await getAll();
    for (final c in all) {
      if (c.vct == vct && !c.isExpired) {
        log('findByVCT: found=true, id=${c.id}', name: 'idonce.credentials');
        return c;
      }
    }
    log('findByVCT: found=false', name: 'idonce.credentials');
    return null;
  }

  Future<void> remove(String id) async {
    log('remove: id=$id', name: 'idonce.credentials');
    final all = await getAll();
    all.removeWhere((c) => c.id == id);
    await _storage.write(
      key: _key,
      value: jsonEncode(all.map((c) => c.toJson()).toList()),
    );
    log('remove: completed, remaining=${all.length}', name: 'idonce.credentials');
  }

  Future<void> clearAll() async {
    log('clearAll: CLEARING ALL CREDENTIALS', name: 'idonce.credentials');
    await _storage.delete(key: _key);
    log('clearAll: completed', name: 'idonce.credentials');
  }
}

class StoredCredential {
  final String id;
  final String vct;
  final String issuer;
  final DateTime issuedAt;
  final DateTime expiresAt;
  final String rawCredential;
  final String displayName;
  final List<String> claims;

  StoredCredential({
    required this.id,
    required this.vct,
    required this.issuer,
    required this.issuedAt,
    required this.expiresAt,
    required this.rawCredential,
    required this.displayName,
    required this.claims,
  });

  bool get isExpired => DateTime.now().isAfter(expiresAt);

  factory StoredCredential.fromJson(Map<String, dynamic> json) {
    return StoredCredential(
      id: json['id'],
      vct: json['vct'],
      issuer: json['issuer'],
      issuedAt: DateTime.parse(json['issued_at']),
      expiresAt: DateTime.parse(json['expires_at']),
      rawCredential: json['raw_credential'],
      displayName: json['display_name'],
      claims: List<String>.from(json['claims']),
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'vct': vct,
    'issuer': issuer,
    'issued_at': issuedAt.toIso8601String(),
    'expires_at': expiresAt.toIso8601String(),
    'raw_credential': rawCredential,
    'display_name': displayName,
    'claims': claims,
  };
}
