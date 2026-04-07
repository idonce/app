import 'dart:math';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/crypto/jwt_builder.dart';
import '../../core/providers.dart';

// Legacy verify controller — used by consent_screen for old JSON QR format.
// New flow uses OpenID4VCI (credential_offer_handler) + OpenID4VP (vp_handler).

final verifyControllerProvider =
    AsyncNotifierProvider<VerifyController, void>(VerifyController.new);

class VerifyController extends AsyncNotifier<void> {
  @override
  Future<void> build() async {}

  Future<String?> createProof({
    required String nonce,
    required String platform,
    List<String> claims = const ['biometric_confirmed'],
    Duration? permissionDuration,
    String? checkId,
  }) async {
    state = const AsyncLoading();
    final storage = ref.read(identityStorageProvider);
    final verificationId = _generateVerificationId();

    try {
      final biometrics = ref.read(biometricServiceProvider);
      final jwtBuilder = ref.read(jwtBuilderProvider);

      final authenticated = await biometrics.authenticate(
        reason: 'Authenticate to create verification proof',
      );
      if (!authenticated) {
        await storage.addAuditEntry(
          verificationId: verificationId, platform: platform,
          nonce: nonce, claimsShared: claims, succeeded: false,
        );
        state = AsyncError('Authentication failed', StackTrace.current);
        return null;
      }

      final jwt = await jwtBuilder.buildProofToken(
        nonce: nonce, platform: platform, claims: claims,
      );

      await storage.addVerificationEntry(platform: platform, nonce: nonce);
      await storage.addAuditEntry(
        verificationId: verificationId, platform: platform,
        nonce: nonce, claimsShared: claims, succeeded: true,
      );
      await storage.addPermission(
        id: verificationId, platform: platform, claims: claims,
        expiresAt: permissionDuration != null ? DateTime.now().add(permissionDuration) : null,
      );

      state = const AsyncData(null);
      return jwt;
    } catch (e, st) {
      await storage.addAuditEntry(
        verificationId: verificationId, platform: platform,
        nonce: nonce, claimsShared: claims, succeeded: false,
      );
      state = AsyncError(e, st);
      return null;
    }
  }

  static String _generateVerificationId() {
    final ts = DateTime.now().millisecondsSinceEpoch.toRadixString(16);
    final rng = Random.secure();
    final hex = List.generate(6, (_) => rng.nextInt(256).toRadixString(16).padLeft(2, '0')).join();
    return '$ts-$hex';
  }
}
