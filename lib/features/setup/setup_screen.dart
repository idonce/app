import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'setup_controller.dart';

class SetupScreen extends ConsumerStatefulWidget {
  const SetupScreen({super.key});

  @override
  ConsumerState<SetupScreen> createState() => _SetupScreenState();
}

class _SetupScreenState extends ConsumerState<SetupScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _pulseController;

  @override
  void initState() {
    super.initState();
    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 2),
    )..repeat(reverse: true);
  }

  @override
  void dispose() {
    _pulseController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(setupControllerProvider);
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(title: const Text('Create Identity')),
      body: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            AnimatedBuilder(
              animation: _pulseController,
              builder: (context, child) {
                final scale = 1.0 + _pulseController.value * 0.08;
                return Transform.scale(scale: scale, child: child);
              },
              child: Container(
                width: 120,
                height: 120,
                decoration: BoxDecoration(
                  color: theme.colorScheme.primaryContainer,
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  Icons.fingerprint,
                  size: 64,
                  color: theme.colorScheme.primary,
                ),
              ),
            ),
            const SizedBox(height: 32),
            Text(
              'Create Your Identity',
              style: theme.textTheme.headlineMedium?.copyWith(
                fontWeight: FontWeight.bold,
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 16),
            Text(
              'A unique cryptographic keypair will be generated in your '
              'device\'s secure enclave. This identity is bound to your '
              'device and protected by biometrics.',
              style: theme.textTheme.bodyLarge?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
                height: 1.5,
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 16),
            // Security features
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  children: [
                    _FeatureRow(
                      icon: Icons.security,
                      text: 'Stored in Secure Enclave',
                    ),
                    _FeatureRow(
                      icon: Icons.fingerprint,
                      text: 'Protected by biometrics',
                    ),
                    _FeatureRow(
                      icon: Icons.cloud_off,
                      text: 'Never leaves your device',
                    ),
                  ],
                ),
              ),
            ),
            const Spacer(),
            state.when(
              data: (_) => FilledButton.icon(
                onPressed: () async {
                  final success = await ref
                      .read(setupControllerProvider.notifier)
                      .createIdentity();
                  if (success && context.mounted) {
                    context.go('/initial-credential');
                  }
                },
                icon: const Icon(Icons.fingerprint),
                label: const Text('Authenticate & Create'),
              ),
              loading: () => const Column(
                children: [
                  CircularProgressIndicator(),
                  SizedBox(height: 16),
                  Text('Creating your identity...'),
                ],
              ),
              error: (e, _) => _SetupError(
                error: _humanReadableError(e),
                onRetry: () => ref.invalidate(setupControllerProvider),
              ),
            ),
          ],
        ),
      ),
    );
  }

  String _humanReadableError(Object error) {
    final msg = error.toString();
    if (msg.contains('Biometric authentication is not available')) {
      return 'This device does not support biometric authentication '
          '(FaceID, TouchID, or Fingerprint). idonce requires biometrics '
          'to protect your identity.';
    }
    if (msg.contains('Authentication failed')) {
      return 'Biometric authentication was cancelled or failed. '
          'Please try again.';
    }
    if (msg.contains('Failed to generate keypair')) {
      return 'Could not generate a secure keypair. Your device may not '
          'support the required security hardware.';
    }
    return 'An unexpected error occurred: $msg';
  }
}

class _FeatureRow extends StatelessWidget {
  final IconData icon;
  final String text;

  const _FeatureRow({required this.icon, required this.text});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: [
          Icon(icon, size: 20, color: Colors.green.shade600),
          const SizedBox(width: 12),
          Text(text, style: theme.textTheme.bodyMedium),
        ],
      ),
    );
  }
}

class _SetupError extends StatelessWidget {
  final String error;
  final VoidCallback onRetry;

  const _SetupError({required this.error, required this.onRetry});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      children: [
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: theme.colorScheme.errorContainer,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Row(
            children: [
              Icon(Icons.error_outline, color: theme.colorScheme.error),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  error,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onErrorContainer,
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        FilledButton.icon(
          onPressed: onRetry,
          icon: const Icon(Icons.refresh),
          label: const Text('Try Again'),
        ),
      ],
    );
  }
}
