import 'package:flutter_test/flutter_test.dart';
import 'package:idonce_app/core/permissions/granted_permission.dart';

void main() {
  test('GrantedPermission serialization round-trips', () {
    final permission = GrantedPermission(
      id: 'test-id',
      platform: 'example.com',
      claims: ['biometric_confirmed', 'device_bound'],
      grantedAt: DateTime(2026, 3, 18),
      expiresAt: DateTime(2026, 3, 19),
    );

    final json = permission.toJson();
    final restored = GrantedPermission.fromJson(json);

    expect(restored.id, equals('test-id'));
    expect(restored.platform, equals('example.com'));
    expect(restored.claims, equals(['biometric_confirmed', 'device_bound']));
    expect(restored.revoked, isFalse);
  });

  test('isActive is true for non-expired non-revoked permission', () {
    final permission = GrantedPermission(
      id: 'test',
      platform: 'example.com',
      claims: ['biometric_confirmed'],
      grantedAt: DateTime.now(),
      expiresAt: DateTime.now().add(const Duration(hours: 1)),
    );

    expect(permission.isActive, isTrue);
    expect(permission.isExpired, isFalse);
  });

  test('isExpired is true for past expiry', () {
    final permission = GrantedPermission(
      id: 'test',
      platform: 'example.com',
      claims: ['biometric_confirmed'],
      grantedAt: DateTime.now().subtract(const Duration(hours: 2)),
      expiresAt: DateTime.now().subtract(const Duration(hours: 1)),
    );

    expect(permission.isExpired, isTrue);
    expect(permission.isActive, isFalse);
  });

  test('isActive is false when revoked', () {
    final permission = GrantedPermission(
      id: 'test',
      platform: 'example.com',
      claims: ['biometric_confirmed'],
      grantedAt: DateTime.now(),
      expiresAt: DateTime.now().add(const Duration(hours: 1)),
      revoked: true,
    );

    expect(permission.isActive, isFalse);
    expect(permission.isExpired, isFalse);
  });

  test('no expiry means never expired', () {
    final permission = GrantedPermission(
      id: 'test',
      platform: 'example.com',
      claims: ['biometric_confirmed'],
      grantedAt: DateTime.now(),
    );

    expect(permission.isExpired, isFalse);
    expect(permission.isActive, isTrue);
  });

  test('fromJson handles null expires_at', () {
    final json = {
      'id': 'test',
      'platform': 'example.com',
      'claims': ['biometric_confirmed'],
      'granted_at': '2026-03-18T00:00:00.000',
      'expires_at': null,
      'revoked': false,
    };

    final permission = GrantedPermission.fromJson(json);
    expect(permission.expiresAt, isNull);
    expect(permission.isActive, isTrue);
  });
}
