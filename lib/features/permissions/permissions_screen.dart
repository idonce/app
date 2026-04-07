import 'dart:developer';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/permissions/granted_permission.dart';
import '../../core/providers.dart';

final permissionsProvider =
    AsyncNotifierProvider<PermissionsController, List<GrantedPermission>>(
        PermissionsController.new);

class PermissionsController extends AsyncNotifier<List<GrantedPermission>> {
  @override
  Future<List<GrantedPermission>> build() async {
    final storage = ref.read(identityStorageProvider);
    final raw = await storage.getPermissions();
    final permissions = raw.map((e) => GrantedPermission.fromJson(e)).toList()
      ..sort((a, b) => b.grantedAt.compareTo(a.grantedAt));
    log('Permissions loaded: ${permissions.length} entries', name: 'idonce.permissions');
    return permissions;
  }

  Future<void> revoke(String id) async {
    log('Revoking permission: id=$id', name: 'idonce.permissions');
    final storage = ref.read(identityStorageProvider);
    await storage.revokePermission(id);
    ref.invalidateSelf();
  }
}

class PermissionsScreen extends ConsumerWidget {
  const PermissionsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(permissionsProvider);
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(title: const Text('Permissions')),
      body: state.when(
        data: (permissions) {
          if (permissions.isEmpty) {
            return Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.shield_outlined,
                      size: 64, color: theme.colorScheme.outline),
                  const SizedBox(height: 16),
                  Text('No permissions granted yet',
                      style: theme.textTheme.titleMedium),
                  const SizedBox(height: 8),
                  Text(
                    'Permissions appear here after you\nverify with a platform.',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.outline,
                    ),
                    textAlign: TextAlign.center,
                  ),
                ],
              ),
            );
          }

          final active =
              permissions.where((p) => p.isActive).toList();
          final inactive =
              permissions.where((p) => !p.isActive).toList();

          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              if (active.isNotEmpty) ...[
                Padding(
                  padding: const EdgeInsets.only(left: 4, bottom: 8),
                  child: Text('Active',
                      style: theme.textTheme.titleSmall
                          ?.copyWith(fontWeight: FontWeight.w600)),
                ),
                ...active.map((p) => _PermissionCard(permission: p)),
                const SizedBox(height: 16),
              ],
              if (inactive.isNotEmpty) ...[
                Padding(
                  padding: const EdgeInsets.only(left: 4, bottom: 8),
                  child: Text('Expired / Revoked',
                      style: theme.textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w600,
                        color: theme.colorScheme.outline,
                      )),
                ),
                ...inactive.map((p) => _PermissionCard(permission: p)),
              ],
            ],
          );
        },
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text('Error: $e')),
      ),
    );
  }
}

class _PermissionCard extends ConsumerWidget {
  final GrantedPermission permission;

  const _PermissionCard({required this.permission});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final isActive = permission.isActive;

    return Card(
      color: isActive ? null : theme.colorScheme.surfaceContainerHighest,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(
                  isActive ? Icons.verified_user : Icons.shield_outlined,
                  color: isActive
                      ? theme.colorScheme.primary
                      : theme.colorScheme.outline,
                  size: 20,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    permission.platform,
                    style: theme.textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w600,
                      color: isActive ? null : theme.colorScheme.outline,
                    ),
                  ),
                ),
                if (permission.revoked)
                  _StatusChip(label: 'Revoked', color: theme.colorScheme.error)
                else if (permission.isExpired)
                  _StatusChip(
                      label: 'Expired', color: theme.colorScheme.outline)
                else
                  _StatusChip(
                      label: 'Active', color: Colors.green.shade600),
              ],
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 6,
              runSpacing: 4,
              children: permission.claims
                  .map((c) => Chip(
                        label: Text(c,
                            style: theme.textTheme.labelSmall),
                        visualDensity: VisualDensity.compact,
                        padding: EdgeInsets.zero,
                      ))
                  .toList(),
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Icon(Icons.calendar_today,
                    size: 14, color: theme.colorScheme.outline),
                const SizedBox(width: 4),
                Text(
                  'Granted ${_formatDate(permission.grantedAt)}',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.outline,
                  ),
                ),
                if (permission.expiresAt != null) ...[
                  const SizedBox(width: 12),
                  Icon(Icons.timer_outlined,
                      size: 14, color: theme.colorScheme.outline),
                  const SizedBox(width: 4),
                  Text(
                    'Expires ${_formatDate(permission.expiresAt!)}',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.outline,
                    ),
                  ),
                ],
              ],
            ),
            if (isActive) ...[
              const SizedBox(height: 8),
              Align(
                alignment: Alignment.centerRight,
                child: TextButton.icon(
                  onPressed: () => _confirmRevoke(context, ref),
                  icon: Icon(Icons.block,
                      size: 16, color: theme.colorScheme.error),
                  label: Text('Revoke',
                      style: TextStyle(color: theme.colorScheme.error)),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Future<void> _confirmRevoke(BuildContext context, WidgetRef ref) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Revoke Permission?'),
        content: Text(
          'This will revoke the permission granted to "${permission.platform}". '
          'They will need to request verification again.\n\n'
          'Note: Data already shared during verification cannot be recalled. '
          'This only prevents future verifications with this platform.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            style: FilledButton.styleFrom(
              backgroundColor: Theme.of(context).colorScheme.error,
            ),
            child: const Text('Revoke'),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      ref.read(permissionsProvider.notifier).revoke(permission.id);
    }
  }

  String _formatDate(DateTime dt) {
    return '${dt.year}-${dt.month.toString().padLeft(2, '0')}-${dt.day.toString().padLeft(2, '0')}';
  }
}

class _StatusChip extends StatelessWidget {
  final String label;
  final Color color;

  const _StatusChip({required this.label, required this.color});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.15),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Text(
        label,
        style: Theme.of(context)
            .textTheme
            .labelSmall
            ?.copyWith(color: color, fontWeight: FontWeight.w600),
      ),
    );
  }
}
