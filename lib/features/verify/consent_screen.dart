import 'dart:developer';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/claims/claim_type.dart';
import 'verify_controller.dart';

class ConsentScreen extends ConsumerStatefulWidget {
  final Map<String, dynamic> challenge;

  const ConsentScreen({super.key, required this.challenge});

  @override
  ConsumerState<ConsentScreen> createState() => _ConsentScreenState();
}

class _ConsentScreenState extends ConsumerState<ConsentScreen> {
  bool _isVerifying = false;
  String? _error;
  final Set<String> _selectedClaims = {'biometric_confirmed', 'device_bound'};
  Duration? _permissionDuration = const Duration(hours: 24);

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final platform = widget.challenge['platform'] as String;

    return Scaffold(
      appBar: AppBar(title: const Text('Verification Request')),
      body: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          children: [
            const Spacer(),
            Container(
              width: 88,
              height: 88,
              decoration: BoxDecoration(
                color: theme.colorScheme.primaryContainer,
                shape: BoxShape.circle,
              ),
              child: Icon(
                Icons.shield_outlined,
                size: 44,
                color: theme.colorScheme.primary,
              ),
            ),
            const SizedBox(height: 24),
            Text(
              platform,
              style: theme.textTheme.headlineSmall?.copyWith(
                fontWeight: FontWeight.bold,
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 8),
            Text(
              'wants to verify your identity.',
              style: theme.textTheme.bodyLarge?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 32),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Select claims to share:',
                      style: theme.textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 8),
                    ...ClaimType.values.map((claim) {
                      final isSelected = _selectedClaims.contains(claim.key);
                      final isEnabled = claim.isAvailable && !_isVerifying;
                      return CheckboxListTile(
                        value: isSelected,
                        onChanged: claim.isRequired || !claim.isAvailable
                            ? null
                            : (value) {
                                setState(() {
                                  if (value == true) {
                                    _selectedClaims.add(claim.key);
                                  } else {
                                    _selectedClaims.remove(claim.key);
                                  }
                                });
                              },
                        secondary: Icon(
                          claim.icon,
                          color: isEnabled
                              ? theme.colorScheme.primary
                              : theme.colorScheme.outline,
                        ),
                        title: Text(
                          claim.displayName +
                              (claim.isRequired
                                  ? ' (required)'
                                  : !claim.isAvailable
                                      ? ' (coming soon)'
                                      : ''),
                          style: theme.textTheme.bodyMedium?.copyWith(
                            color: claim.isAvailable
                                ? null
                                : theme.colorScheme.outline,
                          ),
                        ),
                        subtitle: Text(
                          claim.description,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: theme.colorScheme.outline,
                          ),
                        ),
                        dense: true,
                        contentPadding: EdgeInsets.zero,
                        controlAffinity: ListTileControlAffinity.leading,
                      );
                    }),
                    const Divider(),
                    Text(
                      'Permission duration:',
                      style: theme.textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Wrap(
                      spacing: 8,
                      children: [
                        _DurationChip(
                          label: '1 hour',
                          selected: _permissionDuration == const Duration(hours: 1),
                          onTap: _isVerifying ? null : () => setState(() => _permissionDuration = const Duration(hours: 1)),
                        ),
                        _DurationChip(
                          label: '24 hours',
                          selected: _permissionDuration == const Duration(hours: 24),
                          onTap: _isVerifying ? null : () => setState(() => _permissionDuration = const Duration(hours: 24)),
                        ),
                        _DurationChip(
                          label: '7 days',
                          selected: _permissionDuration == const Duration(days: 7),
                          onTap: _isVerifying ? null : () => setState(() => _permissionDuration = const Duration(days: 7)),
                        ),
                        _DurationChip(
                          label: 'No expiry',
                          selected: _permissionDuration == null,
                          onTap: _isVerifying ? null : () => setState(() => _permissionDuration = null),
                        ),
                      ],
                    ),
                    const Divider(),
                    _InfoRow(
                      icon: Icons.visibility_off,
                      iconColor: theme.colorScheme.outline,
                      text: 'No personal data or tracking',
                    ),
                  ],
                ),
              ),
            ),
            if (_error != null) ...[
              const SizedBox(height: 16),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: theme.colorScheme.errorContainer,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Row(
                  children: [
                    Icon(Icons.error_outline, size: 20,
                        color: theme.colorScheme.error),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        _error!,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: theme.colorScheme.onErrorContainer,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
            const Spacer(),
            if (_isVerifying)
              const Column(
                children: [
                  CircularProgressIndicator(),
                  SizedBox(height: 12),
                  Text('Authenticating...'),
                ],
              )
            else ...[
              FilledButton.icon(
                onPressed: _verify,
                icon: const Icon(Icons.fingerprint),
                label: const Text('Verify with Biometrics'),
              ),
              const SizedBox(height: 12),
              OutlinedButton(
                onPressed: () => context.pop(),
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size(double.infinity, 56),
                ),
                child: const Text('Decline'),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Future<void> _verify() async {
    final platform = widget.challenge['platform'] as String;
    final nonce = widget.challenge['nonce'] as String;
    final claims = _selectedClaims.toList();
    log('Verification start: platform=$platform, nonce=$nonce, claims=$claims, permissionDuration=$_permissionDuration', name: 'idonce.consent');

    setState(() {
      _isVerifying = true;
      _error = null;
    });

    final jwt = await ref
        .read(verifyControllerProvider.notifier)
        .createProof(
          nonce: nonce,
          platform: platform,
          claims: claims,
          permissionDuration: _permissionDuration,
          checkId: widget.challenge['check_id'] as String?,
        );

    if (!mounted) return;

    if (jwt != null) {
      log('Verification succeeded', name: 'idonce.consent');
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: const Row(
            children: [
              Icon(Icons.check_circle, color: Colors.white, size: 20),
              SizedBox(width: 8),
              Text('Verification sent successfully'),
            ],
          ),
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
        ),
      );
      context.go('/home');
    } else {
      log('Verification failed', name: 'idonce.consent');
      setState(() {
        _isVerifying = false;
        _error = 'Verification failed. Please try again.';
      });
    }
  }
}

class _DurationChip extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback? onTap;

  const _DurationChip({
    required this.label,
    required this.selected,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return ChoiceChip(
      label: Text(label),
      selected: selected,
      onSelected: onTap != null ? (_) => onTap!() : null,
      selectedColor: theme.colorScheme.primaryContainer,
      visualDensity: VisualDensity.compact,
    );
  }
}

class _InfoRow extends StatelessWidget {
  final IconData icon;
  final Color iconColor;
  final String text;

  const _InfoRow({
    required this.icon,
    required this.iconColor,
    required this.text,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: [
          Icon(icon, size: 20, color: iconColor),
          const SizedBox(width: 12),
          Expanded(
            child: Text(text, style: Theme.of(context).textTheme.bodyMedium),
          ),
        ],
      ),
    );
  }
}
