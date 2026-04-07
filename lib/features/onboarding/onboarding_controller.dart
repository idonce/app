import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/providers.dart';

final onboardingControllerProvider =
    AsyncNotifierProvider<OnboardingController, bool>(OnboardingController.new);

class OnboardingController extends AsyncNotifier<bool> {
  @override
  Future<bool> build() async {
    final storage = ref.read(identityStorageProvider);
    return storage.hasIdentity();
  }
}
