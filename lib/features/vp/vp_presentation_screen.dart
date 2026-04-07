import 'dart:developer';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/openid4vp/vp_handler.dart';
import '../../core/providers.dart';
import '../../core/credentials/credential_store.dart';
import '../home/home_controller.dart';
import '../history/history_controller.dart';
import '../log/log_screen.dart';
import '../claims/claims_screen.dart';

class VPPresentationScreen extends ConsumerStatefulWidget {
  final String requestUri;

  const VPPresentationScreen({super.key, required this.requestUri});

  @override
  ConsumerState<VPPresentationScreen> createState() => _VPPresentationScreenState();
}

class _VPPresentationScreenState extends ConsumerState<VPPresentationScreen> {
  VPAuthorizationRequest? _authReq;
  List<MatchedCredential>? _matches;
  final Set<String> _selectedClaims = {};
  bool _isLoading = true;
  bool _isSubmitting = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _loadAuthorizationRequest();
  }

  Future<void> _loadAuthorizationRequest() async {
    log('loadAuthorizationRequest: requestUri=${widget.requestUri}', name: 'idonce.vp');
    try {
      final handler = ref.read(vpHandlerProvider);
      final authReq = await handler.fetchAuthorizationRequest(widget.requestUri);
      log('loadAuthorizationRequest: clientId=${authReq.clientId}', name: 'idonce.vp');
      final matches = await handler.matchCredentials(authReq);
      log('loadAuthorizationRequest: matches=${matches.length}', name: 'idonce.vp');

      if (!mounted) return;
      setState(() {
        _authReq = authReq;
        _matches = matches;
        _isLoading = false;
        // Pre-select all available claims
        for (final m in matches) {
          _selectedClaims.addAll(m.stored.claims);
        }
      });
    } catch (e, st) {
      log('loadAuthorizationRequest failed: $e', name: 'idonce.vp', error: e, stackTrace: st);
      if (!mounted) return;
      String message;
      if (e.toString().contains('TimeoutException') || e.toString().contains('SocketException')) {
        message = 'Cannot reach the verification server. Check your internet connection.';
      } else {
        message = 'Failed to load request: ${e.toString().replaceAll('Exception: ', '')}';
      }
      setState(() {
        _error = message;
        _isLoading = false;
      });
    }
  }

  Future<void> _submit() async {
    if (_authReq == null || _matches == null || _matches!.isEmpty) return;

    log('submit: clientId=${_authReq!.clientId}, claims=${_selectedClaims.toList()}', name: 'idonce.vp');
    setState(() => _isSubmitting = true);

    // Authenticate with biometrics
    final biometrics = ref.read(biometricServiceProvider);
    final authenticated = await biometrics.authenticate(
      reason: 'Authenticate to share credentials',
    );
    log('submit: biometric result=$authenticated', name: 'idonce.vp');
    if (!authenticated) {
      if (mounted) setState(() { _isSubmitting = false; _error = 'Authentication failed'; });
      return;
    }

    final handler = ref.read(vpHandlerProvider);
    final success = await handler.submitPresentation(
      authReq: _authReq!,
      matches: _matches!,
      selectedClaims: _selectedClaims.toList(),
    );
    log('submit: submission result=$success', name: 'idonce.vp');

    if (!mounted) return;

    if (!success && mounted) {
      setState(() { _isSubmitting = false; _error = 'Verification failed. The server could not verify your credential.'; });
      return;
    }

    if (success) {
      // Save to history, audit log, and permissions
      await _recordVerification();
      // Refresh all data providers
      ref.invalidate(homeControllerProvider);
      ref.invalidate(historyControllerProvider);
      ref.invalidate(auditLogProvider);
      ref.invalidate(logProvider);
      ref.invalidate(claimsProvider);

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: const Row(
            children: [
              Icon(Icons.check_circle, color: Colors.white, size: 20),
              SizedBox(width: 8),
              Text('Credentials shared successfully'),
            ],
          ),
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
        ),
      );
      context.go('/home');
    }
  }

  Future<void> _recordVerification() async {
    final storage = ref.read(identityStorageProvider);
    final platform = _authReq?.clientId ?? 'unknown';
    final nonce = _authReq?.nonce ?? '';
    final claims = _selectedClaims.toList();
    final verificationId = '${DateTime.now().millisecondsSinceEpoch.toRadixString(16)}-vp';

    await storage.addVerificationEntry(
      platform: platform,
      nonce: nonce,
    );

    await storage.addAuditEntry(
      verificationId: verificationId,
      platform: platform,
      nonce: nonce,
      claimsShared: claims,
      succeeded: true,
    );

    await storage.addPermission(
      id: verificationId,
      platform: platform,
      claims: claims,
      expiresAt: DateTime.now().add(const Duration(hours: 24)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(title: const Text('Credential Request')),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : _error != null && _matches == null
              ? _buildError(theme)
              : _buildContent(theme),
    );
  }

  Widget _buildError(ThemeData theme) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.error_outline, size: 64, color: theme.colorScheme.error),
            const SizedBox(height: 16),
            Text('Failed to load request', style: theme.textTheme.titleMedium),
            const SizedBox(height: 8),
            Text(_error!, style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.outline)),
            const SizedBox(height: 24),
            FilledButton(onPressed: () => context.go('/home'), child: const Text('Back')),
          ],
        ),
      ),
    );
  }

  Widget _buildContent(ThemeData theme) {
    final hasMatches = _matches != null && _matches!.isNotEmpty;

    return Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        children: [
          const Spacer(),
          // Verifier info
          Container(
            width: 88,
            height: 88,
            decoration: BoxDecoration(
              color: theme.colorScheme.primaryContainer,
              shape: BoxShape.circle,
            ),
            child: Icon(Icons.shield_outlined, size: 44, color: theme.colorScheme.primary),
          ),
          const SizedBox(height: 24),
          Text(
            _authReq?.clientId ?? 'Unknown',
            style: theme.textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.bold),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 8),
          Text(
            'requests credential verification',
            style: theme.textTheme.bodyLarge?.copyWith(color: theme.colorScheme.onSurfaceVariant),
          ),
          const SizedBox(height: 32),

          if (!hasMatches) ...[
            // No matching credentials
            Card(
              color: theme.colorScheme.errorContainer.withValues(alpha: 0.3),
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Row(
                  children: [
                    Icon(Icons.warning_amber, color: theme.colorScheme.error),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        'No matching credentials found for this request.',
                        style: theme.textTheme.bodyMedium,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ] else ...[
            // Show matched credentials with selectable claims
            for (final match in _matches!) ...[
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Icon(Icons.badge_outlined, color: theme.colorScheme.primary),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              match.stored.displayName,
                              style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w600),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(
                        match.stored.issuer,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: theme.colorScheme.outline,
                          fontFamily: 'monospace',
                          fontSize: 11,
                        ),
                      ),
                      const SizedBox(height: 12),
                      Text('Claims to share:', style: theme.textTheme.labelSmall?.copyWith(color: theme.colorScheme.outline)),
                      const SizedBox(height: 4),
                      ...match.stored.claims.map((claim) {
                        final isSelected = _selectedClaims.contains(claim);
                        return CheckboxListTile(
                          value: isSelected,
                          onChanged: _isSubmitting
                              ? null
                              : (v) => setState(() {
                                    v == true ? _selectedClaims.add(claim) : _selectedClaims.remove(claim);
                                  }),
                          title: Text(claim.replaceAll('_', ' '), style: theme.textTheme.bodyMedium),
                          dense: true,
                          contentPadding: EdgeInsets.zero,
                          controlAffinity: ListTileControlAffinity.leading,
                        );
                      }),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 8),
            ],
          ],

          if (_error != null && hasMatches) ...[
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: theme.colorScheme.errorContainer,
                borderRadius: BorderRadius.circular(8),
              ),
              child: Row(
                children: [
                  Icon(Icons.error_outline, size: 20, color: theme.colorScheme.error),
                  const SizedBox(width: 8),
                  Expanded(child: Text(_error!, style: theme.textTheme.bodySmall)),
                ],
              ),
            ),
          ],

          const Spacer(),
          if (_isSubmitting)
            const Column(
              children: [CircularProgressIndicator(), SizedBox(height: 12), Text('Sharing...')],
            )
          else if (hasMatches) ...[
            FilledButton.icon(
              onPressed: _selectedClaims.isNotEmpty ? _submit : null,
              icon: const Icon(Icons.fingerprint),
              label: const Text('Share with Biometrics'),
            ),
            const SizedBox(height: 12),
            OutlinedButton(
              onPressed: () => context.pop(),
              style: OutlinedButton.styleFrom(minimumSize: const Size(double.infinity, 56)),
              child: const Text('Decline'),
            ),
          ] else ...[
            OutlinedButton(
              onPressed: () => context.go('/home'),
              style: OutlinedButton.styleFrom(minimumSize: const Size(double.infinity, 56)),
              child: const Text('Back to Home'),
            ),
          ],
        ],
      ),
    );
  }
}
