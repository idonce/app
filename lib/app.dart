import 'dart:developer';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'features/onboarding/onboarding_screen.dart';
import 'features/setup/setup_screen.dart';
import 'features/shell/main_shell.dart';
import 'features/verify/scan_screen_factory.dart';
import 'features/verify/consent_screen.dart';
import 'features/vp/vp_presentation_screen.dart';
import 'features/credentials/receive_credential_screen.dart';
import 'features/credentials/initial_credential_screen.dart';
import 'features/credentials/email_verification_screen.dart';
import 'core/linking/deep_link_handler.dart';
import 'core/providers.dart';
import 'shared/theme/app_theme.dart';

final routerProvider = Provider<GoRouter>((ref) {
  return GoRouter(
    initialLocation: '/loading',
    errorBuilder: (context, state) {
      log('Router error: ${state.error}', name: 'idonce.app', level: 1000);
      return _ErrorPage(error: state.error);
    },
    routes: [
      GoRoute(path: '/loading', builder: (_, __) => const _LoadingScreen()),
      GoRoute(path: '/onboarding', builder: (_, __) => const OnboardingScreen()),
      GoRoute(path: '/setup', builder: (_, __) => const SetupScreen()),
      GoRoute(path: '/initial-credential', builder: (_, __) => const InitialCredentialScreen()),
      GoRoute(path: '/email-verification', builder: (_, __) => const EmailVerificationScreen()),

      // Main app with bottom navigation
      GoRoute(path: '/home', builder: (_, __) => const MainShell()),

      // Overlay screens (push on top of shell)
      GoRoute(path: '/scan', builder: (_, __) => const ScanScreen()),
      GoRoute(
        path: '/consent',
        builder: (_, state) {
          final challenge = state.extra as Map<String, dynamic>?;
          if (challenge == null) return const _MissingDataPage(message: 'No challenge data');
          return ConsentScreen(challenge: challenge);
        },
      ),
      GoRoute(
        path: '/receive-credential',
        builder: (_, state) {
          final uri = state.uri.queryParameters['offer_uri'];
          if (uri == null) return const _MissingDataPage(message: 'No offer_uri');
          return ReceiveCredentialScreen(offerUri: Uri.decodeComponent(uri));
        },
      ),
      GoRoute(
        path: '/vp',
        builder: (_, state) {
          final uri = state.uri.queryParameters['request_uri'];
          if (uri == null) return const _MissingDataPage(message: 'No request_uri');
          return VPPresentationScreen(requestUri: Uri.decodeComponent(uri));
        },
      ),
      // Legacy deep link
      GoRoute(
        path: '/verify',
        builder: (_, state) {
          final nonce = state.uri.queryParameters['nonce'];
          final platform = state.uri.queryParameters['platform'];
          if (nonce == null || platform == null) return const _MissingDataPage(message: 'Invalid link');
          return ConsentScreen(challenge: {
            'nonce': nonce, 'platform': platform,
            'timestamp': state.uri.queryParameters['timestamp'] ?? DateTime.now().millisecondsSinceEpoch.toString(),
            if (state.uri.queryParameters['check_id'] != null) 'check_id': state.uri.queryParameters['check_id'],
          });
        },
      ),
    ],
  );
});

class idonceApp extends ConsumerStatefulWidget {
  const idonceApp({super.key});

  @override
  ConsumerState<idonceApp> createState() => _idonceAppState();
}

class _idonceAppState extends ConsumerState<idonceApp> {
  @override
  void initState() {
    super.initState();
    _checkIdentity();
  }

  Future<void> _checkIdentity() async {
    if (!mounted) return;
    final router = ref.read(routerProvider);

    try {
      final storage = ref.read(identityStorageProvider);
      final keypair = ref.read(keypairServiceProvider);
      final hasIdentity = await storage.hasIdentity();
      final hasKey = await keypair.hasKeypair();
      log('hasIdentity=$hasIdentity, hasKey=$hasKey', name: 'idonce.app');

      if (!hasIdentity && !hasKey) {
        log('No identity or key -> /onboarding', name: 'idonce.app');
        if (mounted) router.go('/onboarding');
        return;
      }

      if (!hasIdentity && hasKey) {
        log('Has key but no identity -> saving identity', name: 'idonce.app');
        final id = await keypair.getPublicKeyId();
        await storage.saveIdentity(publicKeyId: id);
      }

      if (hasIdentity && !hasKey) {
        log('Has identity but no key -> generating keypair', name: 'idonce.app');
        await keypair.generateKeypair();
        final id = await keypair.getPublicKeyId();
        await storage.saveIdentity(publicKeyId: id);
      }

      if (mounted) {
        log('Identity check passed -> /home', name: 'idonce.app');
        router.go('/home');
        ref.read(deepLinkHandlerProvider).listen(router);
      }
    } catch (e, st) {
      log('Identity check failed: $e', name: 'idonce.app', level: 1000, error: e, stackTrace: st);
      if (mounted) router.go('/onboarding');
    }
  }

  @override
  Widget build(BuildContext context) {
    final router = ref.watch(routerProvider);
    return MaterialApp.router(
      title: 'idonce',
      theme: AppTheme.light,
      darkTheme: AppTheme.dark,
      themeMode: ThemeMode.light,
      routerConfig: router,
      debugShowCheckedModeBanner: false,
    );
  }
}

class _LoadingScreen extends StatelessWidget {
  const _LoadingScreen();
  @override
  Widget build(BuildContext context) => const Scaffold(body: Center(child: CircularProgressIndicator()));
}

class _ErrorPage extends StatelessWidget {
  final Exception? error;
  const _ErrorPage({this.error});
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Center(child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.error_outline, size: 64, color: Theme.of(context).colorScheme.error),
          const SizedBox(height: 16),
          Text('Page Not Found', style: Theme.of(context).textTheme.headlineSmall),
          const SizedBox(height: 24),
          FilledButton(onPressed: () => context.go('/home'), child: const Text('Go Home')),
        ],
      )),
    );
  }
}

class _MissingDataPage extends StatelessWidget {
  final String message;
  const _MissingDataPage({required this.message});
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(),
      body: Center(child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.warning_amber, size: 64, color: Theme.of(context).colorScheme.error),
          const SizedBox(height: 16),
          Text(message, style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 24),
          FilledButton(onPressed: () => context.go('/home'), child: const Text('Back')),
        ],
      )),
    );
  }
}
