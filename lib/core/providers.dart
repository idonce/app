import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'crypto/keypair_service_base.dart';
import 'biometrics/biometric_service_base.dart';
import 'recovery/backup_service.dart';
import 'credentials/credential_store.dart';
import 'openid4vp/vp_handler.dart';

// Conditional imports: on web (dart.library.js_interop available),
// native files are replaced with web implementations.
import 'crypto/keypair_service.dart'
    if (dart.library.js_interop) 'crypto/web_keypair_service.dart';
import 'crypto/attestation_service.dart'
    if (dart.library.js_interop) 'crypto/web_attestation_service.dart';
import 'biometrics/biometric_service.dart'
    if (dart.library.js_interop) 'biometrics/web_biometric_service.dart';
import 'storage/identity_storage.dart'
    if (dart.library.js_interop) 'storage/web_identity_storage.dart';

final keypairServiceProvider = Provider<KeypairServiceBase>((ref) {
  return KeypairService();
});

final attestationServiceProvider = Provider<AttestationServiceBase>((ref) {
  return AttestationService();
});

final biometricServiceProvider = Provider<BiometricServiceBase>((ref) {
  return BiometricService();
});

final identityStorageProvider = Provider<IdentityStorageBase>((ref) {
  return IdentityStorage();
});

final backupServiceProvider = Provider<BackupService>((ref) {
  return BackupService(
    ref.read(keypairServiceProvider),
    ref.read(identityStorageProvider),
  );
});

// Re-export from their definition files for convenience
// credentialStoreProvider → defined in credential_store.dart
// vpHandlerProvider → defined in vp_handler.dart
