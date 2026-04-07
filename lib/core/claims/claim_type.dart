import 'package:flutter/material.dart';

enum ClaimType {
  biometricConfirmed(
    key: 'biometric_confirmed',
    displayName: 'Biometric Confirmed',
    description: 'Device owner authenticated via biometrics (FaceID/Fingerprint)',
    icon: Icons.fingerprint,
  ),
  deviceBound(
    key: 'device_bound',
    displayName: 'Device Bound',
    description: 'Credential is tied to this physical device',
    icon: Icons.phone_android,
  ),
  ageVerified(
    key: 'age_verified',
    displayName: 'Age Verified',
    description: 'Confirms you meet age requirements',
    icon: Icons.cake_outlined,
  ),
  emailVerified(
    key: 'email_verified',
    displayName: 'Email Verified',
    description: 'Confirms your email address',
    icon: Icons.email_outlined,
  );

  const ClaimType({
    required this.key,
    required this.displayName,
    required this.description,
    required this.icon,
  });

  final String key;
  final String displayName;
  final String description;
  final IconData icon;

  bool get isAvailable =>
      this == ClaimType.biometricConfirmed || this == ClaimType.deviceBound;

  bool get isRequired => this == ClaimType.biometricConfirmed;

  static ClaimType? fromKey(String key) {
    for (final type in values) {
      if (type.key == key) return type;
    }
    return null;
  }
}
