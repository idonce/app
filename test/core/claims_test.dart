import 'package:flutter_test/flutter_test.dart';
import 'package:idonce_app/core/claims/claim_type.dart';

void main() {
  test('Each ClaimType has a unique key', () {
    final keys = ClaimType.values.map((c) => c.key).toSet();
    expect(keys.length, equals(ClaimType.values.length));
  });

  test('biometricConfirmed and deviceBound are available', () {
    expect(ClaimType.biometricConfirmed.isAvailable, isTrue);
    expect(ClaimType.deviceBound.isAvailable, isTrue);
  });

  test('ageVerified and emailVerified are not yet available', () {
    expect(ClaimType.ageVerified.isAvailable, isFalse);
    expect(ClaimType.emailVerified.isAvailable, isFalse);
  });

  test('biometricConfirmed is required', () {
    expect(ClaimType.biometricConfirmed.isRequired, isTrue);
    expect(ClaimType.deviceBound.isRequired, isFalse);
  });

  test('fromKey resolves correctly', () {
    expect(ClaimType.fromKey('biometric_confirmed'), equals(ClaimType.biometricConfirmed));
    expect(ClaimType.fromKey('device_bound'), equals(ClaimType.deviceBound));
    expect(ClaimType.fromKey('nonexistent'), isNull);
  });
}
