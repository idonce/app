import 'dart:developer';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/openid4vci/credential_offer_handler.dart';
import '../../core/providers.dart';

class ReceiveCredentialScreen extends ConsumerStatefulWidget {
  final String offerUri;

  const ReceiveCredentialScreen({super.key, required this.offerUri});

  @override
  ConsumerState<ReceiveCredentialScreen> createState() => _ReceiveCredentialScreenState();
}

class _ReceiveCredentialScreenState extends ConsumerState<ReceiveCredentialScreen> {
  bool _isLoading = true;
  String? _credentialName;
  String? _error;

  @override
  void initState() {
    super.initState();
    _processOffer();
  }

  Future<void> _processOffer() async {
    log('offerUri=${widget.offerUri}', name: 'idonce.credential.receive');
    // Authenticate with biometrics first
    final biometrics = ref.read(biometricServiceProvider);
    final authenticated = await biometrics.authenticate(
      reason: 'Authenticate to receive a new credential',
    );
    log('biometric result=$authenticated', name: 'idonce.credential.receive');
    if (!authenticated) {
      if (mounted) setState(() { _isLoading = false; _error = 'Authentication cancelled'; });
      return;
    }

    final handler = ref.read(credentialOfferHandlerProvider);
    final name = await handler.processOffer(widget.offerUri);
    log('credential result: ${name != null ? 'received "$name"' : 'failed'}', name: 'idonce.credential.receive');

    if (!mounted) return;
    setState(() {
      _isLoading = false;
      _credentialName = name;
      _error = name == null ? 'Failed to receive credential. The issuer may be unreachable.' : null;
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(title: const Text('Receive Credential')),
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: _isLoading
              ? const Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    CircularProgressIndicator(),
                    SizedBox(height: 24),
                    Text('Requesting credential...'),
                  ],
                )
              : _credentialName != null
                  ? Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Container(
                          width: 80,
                          height: 80,
                          decoration: BoxDecoration(
                            color: Colors.green.shade50,
                            shape: BoxShape.circle,
                          ),
                          child: Icon(Icons.check_circle, size: 48, color: Colors.green.shade600),
                        ),
                        const SizedBox(height: 24),
                        Text(
                          'Credential Received',
                          style: theme.textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.bold),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          _credentialName!,
                          style: theme.textTheme.titleMedium?.copyWith(color: theme.colorScheme.primary),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          'Stored securely on your device.',
                          style: theme.textTheme.bodyMedium?.copyWith(color: theme.colorScheme.outline),
                        ),
                        const SizedBox(height: 32),
                        FilledButton(
                          onPressed: () => context.go('/home'),
                          child: const Text('Done'),
                        ),
                      ],
                    )
                  : Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(Icons.error_outline, size: 64, color: theme.colorScheme.error),
                        const SizedBox(height: 16),
                        Text('Could not receive credential', style: theme.textTheme.titleMedium),
                        const SizedBox(height: 8),
                        Text(_error ?? '', style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.outline)),
                        const SizedBox(height: 24),
                        FilledButton(onPressed: () => context.go('/home'), child: const Text('Back')),
                      ],
                    ),
        ),
      ),
    );
  }
}
