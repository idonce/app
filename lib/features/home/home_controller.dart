import 'dart:developer';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/providers.dart';

class IdentityInfo {
  final String publicKeyId;
  final String createdAt;
  final int verificationCount;
  final List<Map<String, dynamic>> recentVerifications;

  IdentityInfo({
    required this.publicKeyId,
    required this.createdAt,
    required this.verificationCount,
    required this.recentVerifications,
  });
}

final homeControllerProvider =
    AsyncNotifierProvider<HomeController, IdentityInfo>(HomeController.new);

class HomeController extends AsyncNotifier<IdentityInfo> {
  @override
  Future<IdentityInfo> build() async {
    final storage = ref.read(identityStorageProvider);
    final publicKeyId = await storage.getPublicKeyId();
    final createdAt = await storage.getCreatedAt();
    final history = await storage.getVerificationHistory();

    if (publicKeyId == null) {
      throw Exception('No identity found');
    }

    log('Identity loaded: publicKeyId=${publicKeyId.substring(0, publicKeyId.length.clamp(0, 16))}..., verificationCount=${history.length}', name: 'idonce.home');

    // Show up to 3 most recent
    final recent = history.length > 3
        ? history.sublist(history.length - 3).reversed.toList()
        : history.reversed.toList();

    return IdentityInfo(
      publicKeyId: publicKeyId,
      createdAt: createdAt ?? 'Unknown',
      verificationCount: history.length,
      recentVerifications: recent,
    );
  }

  Future<void> refresh() async {
    ref.invalidateSelf();
  }
}
