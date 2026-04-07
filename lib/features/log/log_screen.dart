import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/providers.dart';
import '../../shared/widgets/info_sheet.dart';

final logProvider = FutureProvider.autoDispose<List<Map<String, dynamic>>>((ref) async {
  final storage = ref.read(identityStorageProvider);
  final audit = await storage.getAuditLog();
  return audit.reversed.toList();
});

class LogScreen extends ConsumerWidget {
  const LogScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(logProvider);
    final theme = Theme.of(context);

    return CustomScrollView(
        physics: const BouncingScrollPhysics(parent: AlwaysScrollableScrollPhysics()),
        slivers: [
          SliverAppBar.medium(
            title: const Text('Verification Log'),
            actions: [IconButton(icon: const Icon(Icons.help_outline), onPressed: () => showInfoSheet(context,
              title: 'About the Log',
              sections: const [
                InfoSection(icon: Icons.history, title: 'What is the Verification Log?',
                  body: 'Every time you share credentials with a platform, it is recorded here. This gives you full transparency over who received what information and when.'),
                InfoSection(icon: Icons.badge, title: 'Claims Shared',
                  body: 'Each entry shows which specific claims were shared with the platform. For example, "biometric confirmed" and "device bound" — but never personal data like your name.'),
                InfoSection(icon: Icons.check_circle, title: 'Success & Failures',
                  body: 'Green entries mean the verification was successful. Red entries mean something went wrong — for example, if the connection was interrupted or you cancelled the request.'),
                InfoSection(icon: Icons.privacy_tip, title: 'Your Privacy',
                  body: 'The log is stored only on your device. No server has access to your verification history. Platforms only know about their own verification, not others.'),
              ],
            ))],
          ),
          state.when(
            data: (entries) => entries.isEmpty
                ? SliverFillRemaining(child: _EmptyState(theme: theme))
                : SliverPadding(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                    sliver: SliverList.builder(
                      itemCount: entries.length,
                      itemBuilder: (context, i) => _LogEntry(entry: entries[i]),
                    ),
                  ),
            loading: () => const SliverFillRemaining(child: Center(child: CircularProgressIndicator())),
            error: (e, _) => SliverFillRemaining(child: Center(child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text('Error loading log', style: theme.textTheme.titleMedium),
                const SizedBox(height: 12),
                FilledButton(onPressed: () => ref.invalidate(logProvider), child: const Text('Retry')),
              ],
            ))),
          ),
        ],
    );
  }
}

class _EmptyState extends StatelessWidget {
  final ThemeData theme;
  const _EmptyState({required this.theme});
  @override
  Widget build(BuildContext context) {
    return Center(child: Padding(padding: const EdgeInsets.all(32), child: Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Container(width: 80, height: 80,
          decoration: BoxDecoration(color: theme.colorScheme.surfaceContainerHighest, shape: BoxShape.circle),
          child: Icon(Icons.history, size: 40, color: theme.colorScheme.outline)),
        const SizedBox(height: 24),
        Text('No activity yet', style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w600)),
        const SizedBox(height: 8),
        Text('When you share credentials with a platform, it will appear here.',
          style: theme.textTheme.bodyMedium?.copyWith(color: theme.colorScheme.outline), textAlign: TextAlign.center),
      ],
    )));
  }
}

class _LogEntry extends StatelessWidget {
  final Map<String, dynamic> entry;
  const _LogEntry({required this.entry});
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final succeeded = entry['succeeded'] as bool? ?? true;
    final platform = entry['platform'] as String? ?? 'Unknown';
    final timestamp = entry['timestamp'] as String? ?? '';
    final claims = (entry['claims_shared'] as List<dynamic>?)?.cast<String>() ?? [];
    final verificationId = entry['verification_id'] as String?;

    return Card(margin: const EdgeInsets.only(bottom: 8), child: Padding(padding: const EdgeInsets.all(12),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Container(width: 36, height: 36,
          decoration: BoxDecoration(
            color: succeeded ? Colors.green.shade50 : theme.colorScheme.errorContainer,
            borderRadius: BorderRadius.circular(8)),
          child: Icon(succeeded ? Icons.check_circle : Icons.cancel, size: 18,
            color: succeeded ? Colors.green.shade600 : theme.colorScheme.error)),
        const SizedBox(width: 12),
        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Expanded(child: Text(platform, style: theme.textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w500))),
            Text(_fmtTime(timestamp), style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.outline)),
          ]),
          if (claims.isNotEmpty) ...[
            const SizedBox(height: 6),
            Wrap(spacing: 4, runSpacing: 4, children: claims.map((c) => Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
              decoration: BoxDecoration(color: theme.colorScheme.secondaryContainer, borderRadius: BorderRadius.circular(12)),
              child: Text(c.replaceAll('_', ' '), style: theme.textTheme.labelSmall?.copyWith(color: theme.colorScheme.onSecondaryContainer)),
            )).toList()),
          ],
          if (verificationId != null) ...[
            const SizedBox(height: 4),
            Text('ID: $verificationId', style: theme.textTheme.labelSmall?.copyWith(color: theme.colorScheme.outline, fontFamily: 'monospace')),
          ],
          Text(_fmtDate(timestamp), style: theme.textTheme.labelSmall?.copyWith(color: theme.colorScheme.outline)),
        ])),
      ]),
    ));
  }

  String _fmtTime(String iso) { final dt = DateTime.tryParse(iso); return dt == null ? '' : '${dt.hour.toString().padLeft(2,'0')}:${dt.minute.toString().padLeft(2,'0')}'; }
  String _fmtDate(String iso) {
    final dt = DateTime.tryParse(iso); if (dt == null) return '';
    final d = DateTime.now().difference(dt);
    if (d.inMinutes < 1) return 'Just now'; if (d.inMinutes < 60) return '${d.inMinutes}m ago';
    if (d.inHours < 24) return '${d.inHours}h ago'; if (d.inDays < 7) return '${d.inDays}d ago';
    return '${dt.day}.${dt.month}.${dt.year}';
  }
}
