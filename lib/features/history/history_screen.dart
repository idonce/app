import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'history_controller.dart';

class HistoryScreen extends ConsumerWidget {
  const HistoryScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final auditState = ref.watch(auditLogProvider);
    final historyState = ref.watch(historyControllerProvider);
    final theme = Theme.of(context);

    // Prefer audit log if available, fall back to old history
    final effectiveState = auditState.whenOrNull(
      data: (entries) => entries.isNotEmpty ? entries : null,
    );

    final entries = effectiveState ?? historyState.valueOrNull ?? [];
    final isLoading = auditState.isLoading && historyState.isLoading;
    final hasError = auditState.hasError && historyState.hasError;

    if (isLoading) {
      return Scaffold(
        appBar: AppBar(title: const Text('Verification History')),
        body: const Center(child: CircularProgressIndicator()),
      );
    }

    if (hasError) {
      return Scaffold(
        appBar: AppBar(title: const Text('Verification History')),
        body: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(Icons.error_outline, size: 48,
                  color: theme.colorScheme.error),
              const SizedBox(height: 16),
              Text('Could not load history',
                  style: theme.textTheme.titleMedium),
              const SizedBox(height: 8),
              FilledButton(
                onPressed: () {
                  ref.invalidate(auditLogProvider);
                  ref.invalidate(historyControllerProvider);
                },
                child: const Text('Retry'),
              ),
            ],
          ),
        ),
      );
    }

    return Scaffold(
      appBar: AppBar(title: const Text('Verification History')),
      body: entries.isEmpty
          ? Center(
              child: Padding(
                padding: const EdgeInsets.all(32),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Container(
                      width: 80,
                      height: 80,
                      decoration: BoxDecoration(
                        color: theme.colorScheme.surfaceContainerHighest,
                        shape: BoxShape.circle,
                      ),
                      child: Icon(
                        Icons.history,
                        size: 40,
                        color: theme.colorScheme.outline,
                      ),
                    ),
                    const SizedBox(height: 24),
                    Text(
                      'No verifications yet',
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'When you verify your identity on a platform, '
                      'it will appear here.',
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: theme.colorScheme.outline,
                      ),
                      textAlign: TextAlign.center,
                    ),
                  ],
                ),
              ),
            )
          : _buildEntryList(entries, theme),
    );
  }

  Widget _buildEntryList(List<Map<String, dynamic>> entries, ThemeData theme) {
    final grouped = _groupByDate(entries);

    return ListView.builder(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      itemCount: grouped.length,
      itemBuilder: (context, index) {
        final group = grouped[grouped.length - 1 - index]; // newest first
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(4, 16, 0, 8),
              child: Text(
                group.label,
                style: theme.textTheme.labelMedium?.copyWith(
                  color: theme.colorScheme.outline,
                  fontWeight: FontWeight.w600,
                  letterSpacing: 0.5,
                ),
              ),
            ),
            ...group.entries.reversed.map(
              (entry) => _buildEntryCard(entry, theme),
            ),
          ],
        );
      },
    );
  }

  Widget _buildEntryCard(Map<String, dynamic> entry, ThemeData theme) {
    final succeeded = entry['succeeded'] as bool?;
    final claimsShared = entry['claims_shared'] as List<dynamic>?;
    final verificationId = entry['verification_id'] as String?;
    final isAuditEntry = succeeded != null;

    final iconData = isAuditEntry
        ? (succeeded == true ? Icons.check_circle : Icons.cancel)
        : Icons.verified;
    final iconColor = isAuditEntry
        ? (succeeded == true ? Colors.green.shade600 : theme.colorScheme.error)
        : theme.colorScheme.primary;
    final bgColor = isAuditEntry
        ? (succeeded == true
            ? Colors.green.shade50
            : theme.colorScheme.errorContainer)
        : theme.colorScheme.primaryContainer;

    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: bgColor,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(iconData, size: 20, color: iconColor),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    entry['platform'] ?? 'Unknown',
                    style: theme.textTheme.bodyLarge?.copyWith(
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    _formatTime(entry['timestamp'] as String?),
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.outline,
                    ),
                  ),
                  if (claimsShared != null && claimsShared.isNotEmpty) ...[
                    const SizedBox(height: 6),
                    Wrap(
                      spacing: 4,
                      runSpacing: 4,
                      children: claimsShared
                          .map((c) => _ClaimChip(label: c.toString()))
                          .toList(),
                    ),
                  ],
                  if (verificationId != null) ...[
                    const SizedBox(height: 4),
                    Text(
                      'ID: $verificationId',
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: theme.colorScheme.outline,
                        fontFamily: 'monospace',
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  List<_DateGroup> _groupByDate(List<Map<String, dynamic>> entries) {
    final groups = <String, _DateGroup>{};
    for (final entry in entries) {
      final ts = entry['timestamp'] as String?;
      final dt = ts != null ? DateTime.tryParse(ts) : null;
      final key = dt != null
          ? '${dt.year}-${dt.month.toString().padLeft(2, '0')}-${dt.day.toString().padLeft(2, '0')}'
          : 'unknown';
      final label = dt != null ? _formatDateLabel(dt) : 'Unknown Date';
      groups.putIfAbsent(key, () => _DateGroup(label: label, entries: []));
      groups[key]!.entries.add(entry);
    }
    return groups.values.toList();
  }

  String _formatDateLabel(DateTime dt) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final date = DateTime(dt.year, dt.month, dt.day);
    final diff = today.difference(date).inDays;

    if (diff == 0) return 'Today';
    if (diff == 1) return 'Yesterday';
    if (diff < 7) return '$diff days ago';

    final months = [
      'January', 'February', 'March', 'April', 'May', 'June',
      'July', 'August', 'September', 'October', 'November', 'December',
    ];
    return '${months[dt.month - 1]} ${dt.day}, ${dt.year}';
  }

  String _formatTime(String? iso) {
    if (iso == null) return '';
    final dt = DateTime.tryParse(iso);
    if (dt == null) return iso;
    return '${dt.hour.toString().padLeft(2, '0')}:'
        '${dt.minute.toString().padLeft(2, '0')}';
  }
}

class _DateGroup {
  final String label;
  final List<Map<String, dynamic>> entries;

  _DateGroup({required this.label, required this.entries});
}

class _ClaimChip extends StatelessWidget {
  final String label;

  const _ClaimChip({required this.label});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(
        color: theme.colorScheme.secondaryContainer,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Text(
        label.replaceAll('_', ' '),
        style: theme.textTheme.labelSmall?.copyWith(
          color: theme.colorScheme.onSecondaryContainer,
        ),
      ),
    );
  }
}
