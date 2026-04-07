import 'dart:developer';

import 'package:flutter/foundation.dart' show kDebugMode;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/openid4vci/credential_offer_handler.dart';
import '../../core/config.dart';
import '../claims/claims_screen.dart';

final _defaultIssuerUrl = const String.fromEnvironment('IDONCE_ISSUER_URL').isNotEmpty
    ? const String.fromEnvironment('IDONCE_ISSUER_URL')
    : kDebugMode
        ? 'http://localhost:8080'
        : 'https://www.idonce.com';

class InitialCredentialScreen extends ConsumerStatefulWidget {
  const InitialCredentialScreen({super.key});

  @override
  ConsumerState<InitialCredentialScreen> createState() => _InitialCredentialScreenState();
}

class _InitialCredentialScreenState extends ConsumerState<InitialCredentialScreen> {
  _Phase _phase = _Phase.explain;
  String? _credentialName;
  String? _error;

  Future<void> _requestCredential() async {
    setState(() => _phase = _Phase.requesting);

    try {
      log('Requesting credential from $_defaultIssuerUrl', name: 'idonce.credential.initial');
      final handler = ref.read(credentialOfferHandlerProvider);
      final name = await handler.processOfferFromIssuer(_defaultIssuerUrl);

      if (!mounted) return;

      if (name != null) {
        log('Credential received: $name', name: 'idonce.credential.initial');
        ref.invalidate(claimsProvider);
        setState(() {
          _phase = _Phase.success;
          _credentialName = name;
        });
        await Future.delayed(const Duration(seconds: 2));
        if (mounted) context.go('/home');
      } else {
        log('Credential request returned null', name: 'idonce.credential.initial');
        setState(() {
          _phase = _Phase.failed;
          _error = 'Could not reach the idonce server.';
        });
      }
    } catch (e, st) {
      log('Credential request failed: $e', name: 'idonce.credential.initial', level: 1000, error: e, stackTrace: st);
      if (!mounted) return;
      setState(() {
        _phase = _Phase.failed;
        _error = 'Connection failed.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(28),
          child: SizedBox.expand(
            child: switch (_phase) {
              _Phase.explain => _buildExplain(theme),
              _Phase.requesting => _buildRequesting(theme),
              _Phase.success => _buildSuccess(theme),
              _Phase.failed => _buildFailed(theme),
            },
          ),
        ),
      ),
    );
  }

  Widget _buildExplain(ThemeData theme) {
    return Column(
      children: [
        const Spacer(),
        Container(
          width: 100,
          height: 100,
          decoration: BoxDecoration(
            color: theme.colorScheme.primaryContainer,
            shape: BoxShape.circle,
          ),
          child: Icon(Icons.verified_user_outlined, size: 48, color: theme.colorScheme.primary),
        ),
        const SizedBox(height: 28),
        Text(
          'Get Your Credential',
          style: theme.textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.bold),
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: 12),
        Text(
          'To prove you\'re human, your app needs a credential from a trusted issuer. '
          'We\'ll request one from idonce now.',
          style: theme.textTheme.bodyLarge?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
            height: 1.5,
          ),
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: 28),

        // Transparent data flow
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'What happens:',
                  style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: 12),
                _StepRow(
                  icon: Icons.dns_outlined,
                  iconColor: theme.colorScheme.primary,
                  title: 'Connect to issuer',
                  subtitle: _defaultIssuerUrl,
                ),
                _StepRow(
                  icon: Icons.fingerprint,
                  iconColor: theme.colorScheme.primary,
                  title: 'Prove device ownership',
                  subtitle: 'Your device signs a cryptographic proof (no personal data)',
                ),
                _StepRow(
                  icon: Icons.badge_outlined,
                  iconColor: theme.colorScheme.primary,
                  title: 'Receive credential',
                  subtitle: '"Human Verification" — stored only on your device',
                ),
                const Divider(),
                _StepRow(
                  icon: Icons.visibility_off,
                  iconColor: theme.colorScheme.outline,
                  title: 'What is NOT shared',
                  subtitle: 'No name, email, location, or personal data',
                ),
              ],
            ),
          ),
        ),

        const Spacer(),
        const SizedBox(height: 24),
        FilledButton.icon(
          onPressed: _requestCredential,
          icon: const Icon(Icons.download_rounded),
          label: const Text('Request Credential'),
        ),
        const SizedBox(height: 12),
        TextButton(
          onPressed: () => context.go('/home'),
          child: Text(
            'Skip for now',
            style: TextStyle(color: theme.colorScheme.outline),
          ),
        ),
      ],
    );
  }

  Widget _buildRequesting(ThemeData theme) {
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        const CircularProgressIndicator(),
        const SizedBox(height: 28),
        Text(
          'Requesting credential...',
          style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w600),
        ),
        const SizedBox(height: 12),
        Text(
          'Connecting to $_defaultIssuerUrl',
          style: theme.textTheme.bodySmall?.copyWith(
            color: theme.colorScheme.outline,
            fontFamily: 'monospace',
          ),
        ),
      ],
    );
  }

  Widget _buildSuccess(ThemeData theme) {
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Container(
          width: 100,
          height: 100,
          decoration: BoxDecoration(color: Colors.green.shade50, shape: BoxShape.circle),
          child: Icon(Icons.check_circle, size: 56, color: Colors.green.shade600),
        ),
        const SizedBox(height: 28),
        Text(
          'Credential Received',
          style: theme.textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 12),
        Card(
          child: ListTile(
            leading: Icon(Icons.badge, color: Colors.green.shade600),
            title: Text(_credentialName ?? 'Human Verification'),
            subtitle: Text(
              'Issued by $_defaultIssuerUrl\nStored on your device only',
              style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.outline),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildFailed(ThemeData theme) {
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Container(
          width: 100,
          height: 100,
          decoration: BoxDecoration(color: theme.colorScheme.errorContainer, shape: BoxShape.circle),
          child: Icon(Icons.cloud_off, size: 48, color: theme.colorScheme.error),
        ),
        const SizedBox(height: 28),
        Text('No worries', style: theme.textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.bold)),
        const SizedBox(height: 12),
        Text(
          '${_error ?? ''}\n\nYou can get your credential later by scanning a QR code from any idonce issuer.',
          style: theme.textTheme.bodyLarge?.copyWith(color: theme.colorScheme.onSurfaceVariant),
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: 28),
        FilledButton(
          onPressed: () => context.go('/home'),
          child: const Text('Continue to Home'),
        ),
        const SizedBox(height: 12),
        OutlinedButton(
          onPressed: () {
            setState(() => _phase = _Phase.explain);
          },
          child: const Text('Try Again'),
        ),
      ],
    );
  }
}

class _StepRow extends StatelessWidget {
  final IconData icon;
  final Color iconColor;
  final String title;
  final String subtitle;

  const _StepRow({required this.icon, required this.iconColor, required this.title, required this.subtitle});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 20, color: iconColor),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: theme.textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w500)),
                const SizedBox(height: 2),
                Text(
                  subtitle,
                  style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.outline),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

enum _Phase { explain, requesting, success, failed }
