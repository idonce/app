import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'package:google_fonts/google_fonts.dart';

import '../../core/credentials/credential_store.dart';
import '../../core/providers.dart';
import '../../shared/theme/app_theme.dart';
import '../../shared/widgets/proof_card.dart';
import 'home_controller.dart';

class HomeTab extends ConsumerWidget {
  const HomeTab({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final identityState = ref.watch(homeControllerProvider);
    final theme = Theme.of(context);

    return identityState.when(
      data: (identity) => CustomScrollView(
        physics: const BouncingScrollPhysics(parent: AlwaysScrollableScrollPhysics()),
        slivers: [
          SliverAppBar.medium(title: Text(_greeting())),

          SliverPadding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 32),
            sliver: SliverList.list(children: [
              // Identity card
              // Identity — no card, just content
            Column(
              children: [
                Container(
                  width: 52, height: 52,
                  decoration: BoxDecoration(
                    color: AppTheme.accentLight,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: const Icon(Icons.verified_user, size: 24, color: AppTheme.accent),
                ),
                const SizedBox(height: 14),
                Text('IDENTITY ACTIVE', style: GoogleFonts.spaceGrotesk(
                  fontSize: 14, fontWeight: FontWeight.w700, letterSpacing: 1.5, color: AppTheme.accent)),
                const SizedBox(height: 12),
                ProofCard(
                  label: 'Device ID',
                  value: identity.publicKeyId,
                  onTap: () {
                    Clipboard.setData(ClipboardData(text: identity.publicKeyId));
                    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Device ID copied')));
                  },
                ),
                const SizedBox(height: 6),
                Text('Created ${_formatDate(identity.createdAt)}', style: theme.textTheme.bodySmall),
              ],
            ),
              const SizedBox(height: 16),

              // Missing credential hint
              _MissingCredentialHint(),

              // Last activity
              _LastActivity(recentVerifications: identity.recentVerifications),
              const SizedBox(height: 20),

              // Scan button
              _GradientScanButton(onPressed: () => context.push('/scan')),
            ]),
          ),
        ],
      ),
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (e, _) => Center(child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.error_outline, size: 64, color: theme.colorScheme.error),
          const SizedBox(height: 16),
          FilledButton(onPressed: () => ref.invalidate(homeControllerProvider), child: const Text('Retry')),
        ],
      )),
    );
  }

  String _greeting() {
    final hour = DateTime.now().hour;
    if (hour < 12) return 'Good Morning';
    if (hour < 17) return 'Good Afternoon';
    return 'Good Evening';
  }

  String _formatDate(String iso) {
    final dt = DateTime.tryParse(iso);
    if (dt == null) return iso;
    const months = ['Jan','Feb','Mar','Apr','May','Jun','Jul','Aug','Sep','Oct','Nov','Dec'];
    return '${months[dt.month - 1]} ${dt.day}, ${dt.year}';
  }
}

class _LastActivity extends StatelessWidget {
  final List<Map<String, dynamic>> recentVerifications;
  const _LastActivity({required this.recentVerifications});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    if (recentVerifications.isEmpty) {
      return Card(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(children: [
            Icon(Icons.history, size: 20, color: theme.colorScheme.outline),
            const SizedBox(width: 12),
            Expanded(child: Text('No recent activity', style: theme.textTheme.bodyMedium?.copyWith(color: theme.colorScheme.outline))),
          ]),
        ),
      );
    }

    final last = recentVerifications.first;
    final platform = last['platform'] as String? ?? 'Unknown';
    final timestamp = last['timestamp'] as String? ?? '';

    return Card(
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: () {
          // Navigate to Log tab (index 2 in MainShell)
          // Can't directly switch tab from here, so show a hint
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('See full history in the Log tab'), duration: Duration(seconds: 1)),
          );
        },
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(children: [
            Container(
              width: 36, height: 36,
              decoration: BoxDecoration(
                color: AppTheme.accent.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Icon(Icons.check_circle, size: 18, color: AppTheme.accent),
            ),
            const SizedBox(width: 12),
            Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('Last verification', style: theme.textTheme.bodySmall),
              const SizedBox(height: 2),
              Text(platform, style: theme.textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w500)),
            ])),
            Text(_timeAgo(timestamp), style: theme.textTheme.bodySmall),
            const SizedBox(width: 4),
            Icon(Icons.chevron_right, size: 16, color: theme.colorScheme.outline),
          ]),
        ),
      ),
    );
  }

  String _timeAgo(String iso) {
    final dt = DateTime.tryParse(iso);
    if (dt == null) return '';
    final diff = DateTime.now().difference(dt);
    if (diff.inMinutes < 1) return 'Just now';
    if (diff.inMinutes < 60) return '${diff.inMinutes}m ago';
    if (diff.inHours < 24) return '${diff.inHours}h ago';
    if (diff.inDays < 7) return '${diff.inDays}d ago';
    return '${dt.day}.${dt.month}.${dt.year}';
  }
}

class _MissingCredentialHint extends ConsumerWidget {
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final store = ref.read(credentialStoreProvider);
    final theme = Theme.of(context);

    return FutureBuilder(
      future: store.findByVCT('https://idonce.com/credentials/HumanVerification/v1'),
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) return const SizedBox.shrink();
        if (snapshot.data != null) return const SizedBox.shrink();

        return Padding(
          padding: const EdgeInsets.only(bottom: 16),
          child: Card(
            color: theme.colorScheme.errorContainer.withValues(alpha: 0.4),
            child: InkWell(
              borderRadius: BorderRadius.circular(12),
              onTap: () => context.push('/initial-credential'),
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Row(
                  children: [
                    Icon(Icons.warning_amber_rounded, size: 24, color: theme.colorScheme.error),
                    const SizedBox(width: 12),
                    Expanded(child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('No credential yet', style: theme.textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w600)),
                        const SizedBox(height: 2),
                        Text(
                          'Tap to request your Human Verification credential.',
                          style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant),
                        ),
                      ],
                    )),
                    Icon(Icons.chevron_right, size: 20, color: theme.colorScheme.outline),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

class _GradientScanButton extends StatelessWidget {
  final VoidCallback onPressed;
  const _GradientScanButton({required this.onPressed});

  @override
  Widget build(BuildContext context) {
    return FilledButton.icon(
      onPressed: onPressed,
      icon: const Icon(Icons.qr_code_scanner, size: 22),
      label: const Text('Scan QR Code'),
      style: FilledButton.styleFrom(
        minimumSize: const Size(double.infinity, 54),
        backgroundColor: const Color(0xFF0a0a0a),
        foregroundColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(50)),
        textStyle: TextStyle(fontSize: 16, fontWeight: FontWeight.w600, fontFamily: GoogleFonts.inter().fontFamily),
      ),
    );
  }
}
