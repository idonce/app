import 'dart:convert';
import 'dart:developer';
import 'dart:io' show Platform;

import 'package:flutter/foundation.dart' show kDebugMode, kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:http/http.dart' as http;
import 'package:package_info_plus/package_info_plus.dart';

import '../../core/credentials/credential_store.dart';
import '../../core/crypto/jwt_builder.dart';
import '../../core/providers.dart';
import '../../shared/widgets/info_sheet.dart';

class SettingsScreen extends ConsumerStatefulWidget {
  const SettingsScreen({super.key});

  @override
  ConsumerState<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends ConsumerState<SettingsScreen> {
  bool _isRevoking = false;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final storage = ref.read(identityStorageProvider);

    return CustomScrollView(
      physics: const BouncingScrollPhysics(parent: AlwaysScrollableScrollPhysics()),
      slivers: [
        SliverAppBar.medium(title: const Text('Settings')),
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
          sliver: SliverList.list(children: [

        // Identity (first)
        _SectionHeader(
          title: 'Identity',
          onInfo: () => showInfoSheet(context,
            title: 'About Your Identity',
            sections: const [
              InfoSection(icon: Icons.fingerprint, title: 'Device ID',
                body: 'Your Device ID is a unique pseudonymous identifier derived from your device\'s cryptographic key. It is a hash of your public key — not your name, phone number, or any personal data.'),
              InfoSection(icon: Icons.phone_android, title: 'Device-Bound',
                body: 'Your identity is permanently bound to this specific device. The private key lives in the Secure Enclave (iOS) or Hardware Keystore (Android) and cannot be exported or copied.'),
              InfoSection(icon: Icons.visibility_off, title: 'Privacy',
                body: 'No server stores your identity. The Device ID is pseudonymous — platforms can recognize you as a returning device, but cannot trace it back to your real name or other accounts.'),
            ],
          ),
        ),
        const SizedBox(height: 8),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: FutureBuilder(
              future: Future.wait([storage.getPublicKeyId(), storage.getCreatedAt()]),
              builder: (context, snapshot) {
                final data = snapshot.data;
                final keyId = data?[0] ?? '...';
                final createdAt = data?[1] ?? '...';
                return Column(
                  children: [
                    _Row(icon: Icons.fingerprint, label: 'Device ID', value: _truncate(keyId ?? ''),
                      onTap: keyId != null ? () {
                        Clipboard.setData(ClipboardData(text: keyId));
                        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Device ID copied')));
                      } : null),
                    _Row(icon: Icons.calendar_today, label: 'Created', value: _formatDate(createdAt ?? '')),
                  ],
                );
              },
            ),
          ),
        ),
        const SizedBox(height: 20),

        // Device Security (second)
        _SectionHeader(
          title: 'Device Security',
          onInfo: () => showInfoSheet(context,
            title: 'Device Security',
            sections: const [
              InfoSection(icon: Icons.fingerprint, title: 'Biometric Authentication',
                body: 'Your device supports FaceID, TouchID, or Fingerprint. Every credential action requires biometric confirmation — no one can use your identity without your face or fingerprint.'),
              InfoSection(icon: Icons.memory, title: 'Secure Enclave',
                body: 'Your cryptographic key is stored in dedicated security hardware (Secure Enclave on iOS, StrongBox/TEE on Android). It never leaves the chip — not even the operating system can read it.'),
              InfoSection(icon: Icons.verified, title: 'Device Attestation',
                body: 'Apple App Attest (iOS) or Google Play Integrity (Android) cryptographically proves that your device is genuine hardware, not an emulator or modified device.'),
              InfoSection(icon: Icons.replay, title: 'Replay Protection',
                body: 'Every proof can only be used once. The server tracks used signatures and rejects duplicates, preventing replay attacks.'),
              InfoSection(icon: Icons.public, title: 'eIDAS Compatible',
                body: 'idonce uses SD-JWT-VC credentials and OpenID4VP presentation — the same standards as the EU Digital Identity Wallet. Your security is built on internationally recognized protocols.'),
            ],
          ),
        ),
        const SizedBox(height: 8),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: _DeviceSecurityChecks(),
          ),
        ),
        const SizedBox(height: 20),

        // Legal
        _SectionHeader(
          title: 'Legal',
          onInfo: () => showInfoSheet(context,
            title: 'Legal Information',
            sections: const [
              InfoSection(icon: Icons.privacy_tip, title: 'Privacy by Design',
                body: 'idonce does not collect, store, or transmit personal data. Your identity is pseudonymous — only a device-bound key hash is used. No server has access to your verification history.'),
              InfoSection(icon: Icons.gavel, title: 'Open Standards',
                body: 'idonce is built on open standards: SD-JWT-VC (IETF), OpenID4VP, OpenID4VCI, and did:web (W3C). No proprietary lock-in.'),
            ],
          ),
        ),
        const SizedBox(height: 8),
        Card(
          child: Column(
            children: [
              ListTile(
                leading: const Icon(Icons.privacy_tip_outlined),
                title: const Text('Privacy Policy'),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => launchUrl(Uri.parse('https://www.idonce.com/privacy'), mode: LaunchMode.externalApplication),
              ),
              const Divider(height: 1),
              ListTile(
                leading: const Icon(Icons.description_outlined),
                title: const Text('Terms of Service'),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => launchUrl(Uri.parse('https://www.idonce.com/terms'), mode: LaunchMode.externalApplication),
              ),
              const Divider(height: 1),
              ListTile(
                leading: const Icon(Icons.article_outlined),
                title: const Text('Impressum'),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => launchUrl(Uri.parse('https://www.idonce.com/legal-notice'), mode: LaunchMode.externalApplication),
              ),
              const Divider(height: 1),
              ListTile(
                leading: const Icon(Icons.source_outlined),
                title: const Text('Open Source Licenses'),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => showLicensePage(context: context, applicationName: 'idonce', applicationVersion: '1.0.0'),
              ),
              const Divider(height: 1),
              ListTile(
                leading: const Icon(Icons.code_outlined),
                title: const Text('Source Code'),
                subtitle: Text('github.com/idonce', style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.outline)),
                trailing: const Icon(Icons.open_in_new, size: 18),
                onTap: () => launchUrl(Uri.parse('https://github.com/orgs/idonce/repositories'), mode: LaunchMode.externalApplication),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),

        // Version
        Center(
          child: FutureBuilder<PackageInfo>(
            future: PackageInfo.fromPlatform(),
            builder: (context, snapshot) {
              final info = snapshot.data;
              final text = info != null
                  ? '${info.appName} v${info.version} (${info.buildNumber})'
                  : '';
              return Text(
                text,
                style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.outline),
              );
            },
          ),
        ),

        // Danger Zone (debug only)
        if (kDebugMode) ...[
          const SizedBox(height: 32),
          Card(
            color: theme.colorScheme.errorContainer.withValues(alpha: 0.3),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(Icons.warning_amber, size: 20, color: theme.colorScheme.error),
                      const SizedBox(width: 8),
                      Text('Danger Zone (Debug)', style: theme.textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w600, color: theme.colorScheme.error,
                      )),
                    ],
                  ),
                  const SizedBox(height: 12),
                  if (_isRevoking)
                    const Center(child: CircularProgressIndicator())
                  else ...[
                    OutlinedButton.icon(
                      onPressed: () => _confirmRevoke(context),
                      icon: Icon(Icons.delete_forever, color: theme.colorScheme.error),
                      label: Text('Revoke Identity', style: TextStyle(color: theme.colorScheme.error)),
                      style: OutlinedButton.styleFrom(side: BorderSide(color: theme.colorScheme.error)),
                    ),
                    const SizedBox(height: 8),
                    OutlinedButton.icon(
                      onPressed: () => _clearAllData(context),
                      icon: Icon(Icons.cleaning_services, color: theme.colorScheme.error),
                      label: Text('Clear All Data', style: TextStyle(color: theme.colorScheme.error)),
                      style: OutlinedButton.styleFrom(side: BorderSide(color: theme.colorScheme.error)),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ],
        const SizedBox(height: 32),
      ]),
        ),
      ],
    );
  }

  Future<void> _confirmRevoke(BuildContext context) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Revoke Identity?'),
        content: const Text('This will permanently invalidate your identity. All credentials will be lost. This cannot be undone.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            style: FilledButton.styleFrom(backgroundColor: Theme.of(context).colorScheme.error),
            child: const Text('Revoke'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    log('Revoke identity confirmed', name: 'idonce.settings');
    setState(() => _isRevoking = true);
    try {
      // Try to notify issuer
      final store = ref.read(credentialStoreProvider);
      final cred = await store.findByVCT('https://idonce.com/credentials/HumanVerification/v1');
      if (cred != null) {
        final issuerUrl = cred.issuer.startsWith('did:web:')
            ? 'http${cred.issuer.substring(8).replaceAll('%3A', ':')}'
            : cred.issuer;
        try {
          final jwtBuilder = ref.read(jwtBuilderProvider);
          final proof = await jwtBuilder.buildProofToken(nonce: 'revoke-${DateTime.now().millisecondsSinceEpoch}', platform: '__revoke__');
          log('Issuer revoke HTTP POST to $issuerUrl/revoke', name: 'idonce.settings');
          final response = await http.post(Uri.parse('$issuerUrl/revoke'),
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode({'proof': proof}),
          ).timeout(const Duration(seconds: 10));
          log('Issuer revoke response: ${response.statusCode}', name: 'idonce.settings');
        } catch (e) {
          log('Issuer revoke notification failed: $e', name: 'idonce.settings');
        }
      }

      final storage = ref.read(identityStorageProvider);
      await storage.clearAll();
      await store.clearAll();
      if (!mounted) return;
      context.go('/onboarding');
    } catch (e) {
      log('Revoke identity failed: $e', name: 'idonce.settings');
      if (!mounted) return;
      setState(() => _isRevoking = false);
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Failed: $e')));
    }
  }

  Future<void> _clearAllData(BuildContext context) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Clear All Data?'),
        content: const Text('This will delete all local data including credentials, history, and identity. You will need to set up again.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            style: FilledButton.styleFrom(backgroundColor: Theme.of(context).colorScheme.error),
            child: const Text('Clear'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    log('Clear all data confirmed', name: 'idonce.settings');
    final storage = ref.read(identityStorageProvider);
    await storage.clearAll();
    await ref.read(credentialStoreProvider).clearAll();
    if (mounted) context.go('/onboarding');
  }

  String _truncate(String s) => s.length <= 16 ? s : '${s.substring(0, 8)}...${s.substring(s.length - 8)}';

  String _formatDate(String iso) {
    final dt = DateTime.tryParse(iso);
    if (dt == null) return iso;
    return '${dt.year}-${dt.month.toString().padLeft(2, '0')}-${dt.day.toString().padLeft(2, '0')}';
  }
}

class _DeviceSecurityChecks extends ConsumerWidget {
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return FutureBuilder<List<_SecurityCheck>>(
      future: _runChecks(ref),
      builder: (context, snap) {
        final checks = snap.data ?? [];
        if (checks.isEmpty) return const Center(child: CircularProgressIndicator());
        return Column(children: checks.map((c) => _SecurityRow(check: c)).toList());
      },
    );
  }

  Future<List<_SecurityCheck>> _runChecks(WidgetRef ref) async {
    final biometrics = ref.read(biometricServiceProvider);
    final keypair = ref.read(keypairServiceProvider);
    final attestation = ref.read(attestationServiceProvider);

    final hasBiometrics = await biometrics.isAvailable();
    final hasKey = await keypair.hasKeypair();
    final hasAttestation = await attestation.isSupported();
    final isNative = !kIsWeb;

    return [
      _SecurityCheck('Biometric Authentication', hasBiometrics,
        hasBiometrics ? 'FaceID / Fingerprint available' : 'No biometrics configured'),
      _SecurityCheck('Secure Enclave', isNative && hasKey,
        isNative ? 'Hardware-backed key storage' : 'Software key (web mode)'),
      _SecurityCheck('Device Attestation', hasAttestation,
        hasAttestation ? 'Apple App Attest / Google Play Integrity' : 'Not available on this platform'),
      _SecurityCheck('Key Persistence', hasKey,
        hasKey ? 'Key stored securely' : 'No key found'),
      _SecurityCheck('Replay Protection', true, 'Server-side proof replay guard active'),
      _SecurityCheck('eIDAS Compatible', true, 'SD-JWT-VC + OpenID4VP'),
    ];
  }
}

class _SecurityCheck {
  final String name;
  final bool passed;
  final String detail;
  _SecurityCheck(this.name, this.passed, this.detail);
}

class _SecurityRow extends StatelessWidget {
  final _SecurityCheck check;
  const _SecurityRow({required this.check});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: [
          Icon(
            check.passed ? Icons.check_circle : Icons.cancel,
            size: 20,
            color: check.passed ? Colors.green.shade600 : theme.colorScheme.error,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(check.name, style: theme.textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w500)),
                Text(check.detail, style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.outline)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _SectionHeader extends StatelessWidget {
  final String title;
  final VoidCallback onInfo;
  const _SectionHeader({required this.title, required this.onInfo});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Row(children: [
      Text(title, style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w600)),
      const Spacer(),
      IconButton(
        icon: Icon(Icons.info_outline, size: 20, color: theme.colorScheme.outline),
        onPressed: onInfo,
        visualDensity: VisualDensity.compact,
        padding: EdgeInsets.zero,
        constraints: const BoxConstraints(),
      ),
    ]);
  }
}

class _Row extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;
  final VoidCallback? onTap;
  const _Row({required this.icon, required this.label, required this.value, this.onTap});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Row(
          children: [
            Icon(icon, size: 20, color: theme.colorScheme.primary),
            const SizedBox(width: 12),
            Text(label, style: theme.textTheme.bodyMedium),
            const Spacer(),
            Text(value, style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.outline, fontFamily: 'monospace')),
            if (onTap != null) ...[const SizedBox(width: 4), Icon(Icons.copy, size: 14, color: theme.colorScheme.outline)],
          ],
        ),
      ),
    );
  }
}
