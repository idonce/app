import 'dart:developer';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/providers.dart';

final setupControllerProvider =
    AsyncNotifierProvider<SetupController, void>(SetupController.new);

class SetupController extends AsyncNotifier<void> {
  @override
  Future<void> build() async {}

  Future<bool> createIdentity() async {
    state = const AsyncLoading();
    try {
      final biometrics = ref.read(biometricServiceProvider);
      final keypair = ref.read(keypairServiceProvider);
      final attestation = ref.read(attestationServiceProvider);
      final storage = ref.read(identityStorageProvider);

      // Step 1: Authenticate with biometrics
      log('Checking biometrics availability', name: 'idonce.setup');
      final isAvailable = await biometrics.isAvailable();
      if (!isAvailable) {
        throw Exception('Biometric authentication is not available on this device');
      }

      log('Authenticating with biometrics', name: 'idonce.setup');
      final authenticated = await biometrics.authenticate(
        reason: 'Authenticate to create your idonce identity',
      );
      if (!authenticated) {
        throw Exception('Authentication failed');
      }

      // Step 2: Generate keypair in Secure Enclave
      log('Generating keypair', name: 'idonce.setup');
      await keypair.generateKeypair();

      // Step 3: Get device attestation
      log('Checking attestation support', name: 'idonce.setup');
      final isAttestationSupported = await attestation.isSupported();
      if (isAttestationSupported) {
        final publicKeyId = await keypair.getPublicKeyId();
        log('Requesting attestation for $publicKeyId', name: 'idonce.setup');
        await attestation.getAttestation(publicKeyId);
      }

      // Step 4: Save identity metadata
      final publicKeyId = await keypair.getPublicKeyId();
      log('Saving identity, publicKeyId=$publicKeyId', name: 'idonce.setup');
      await storage.saveIdentity(publicKeyId: publicKeyId);

      log('Identity created successfully, publicKeyId=$publicKeyId', name: 'idonce.setup');
      state = const AsyncData(null);
      return true;
    } catch (e, st) {
      log('Identity creation failed: $e', name: 'idonce.setup', level: 1000, error: e, stackTrace: st);
      state = AsyncError(e, st);
      return false;
    }
  }
}
