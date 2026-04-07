import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../core/credentials/credential_store.dart';
import '../../core/credentials/trusted_issuers.dart';
import '../../core/providers.dart';
import '../../shared/widgets/info_sheet.dart';

final claimsProvider = FutureProvider.autoDispose<_ClaimsData>((ref) async {
  final creds = await ref.read(credentialStoreProvider).getAll();
  final perms = await ref.read(identityStorageProvider).getPermissions();
  return _ClaimsData(credentials: creds, permissions: perms);
});

class _ClaimsData {
  final List<StoredCredential> credentials;
  final List<Map<String, dynamic>> permissions;
  _ClaimsData({required this.credentials, required this.permissions});
}

const _claimDescriptions = <String, String>{
  'biometricConfirmed': 'The device owner authenticated using biometrics (FaceID, TouchID, or Fingerprint).',
  'biometric_confirmed': 'The device owner authenticated using biometrics (FaceID, TouchID, or Fingerprint).',
  'deviceBound': 'The key is stored in the device\'s Secure Enclave. It cannot be copied or transferred.',
  'device_bound': 'The key is stored in the device\'s Secure Enclave. It cannot be copied or transferred.',
  'attestationPlatform': 'Hardware attestation platform: iOS (App Attest), Android (Play Integrity), or Web.',
  'emailVerified': 'The email address has been verified via a one-time code.',
  'email': 'The verified email address (selectively disclosable).',
};

const _claimIcons = <String, IconData>{
  'biometricConfirmed': Icons.fingerprint,
  'biometric_confirmed': Icons.fingerprint,
  'deviceBound': Icons.phone_android,
  'device_bound': Icons.phone_android,
  'attestationPlatform': Icons.security,
  'emailVerified': Icons.mark_email_read,
  'email': Icons.email,
};

const _credentialColors = <String, Color>{
  'HumanVerification': Color(0xFF8b5cf6),
  'EmailVerification': Color(0xFF3b82f6),
};

const _credentialIcons = <String, IconData>{
  'HumanVerification': Icons.verified_user,
  'EmailVerification': Icons.mark_email_read,
};

class ClaimsScreen extends ConsumerWidget {
  const ClaimsScreen({super.key});

  static void _showHelp(BuildContext context) => showInfoSheet(context,
    title: 'About Credentials',
    sections: const [
      InfoSection(icon: Icons.wallet, title: 'What are Credentials?',
        body: 'Credentials are digital proofs stored on your device — like digital versions of your ID card, driver\'s license, or certificates. Each one contains specific claims (verified facts) about you.'),
      InfoSection(icon: Icons.fingerprint, title: 'How do I get them?',
        body: 'You receive credentials from issuers by scanning their QR code. Your device proves its identity via biometrics and hardware attestation, then the issuer sends back a signed credential.'),
      InfoSection(icon: Icons.visibility_off, title: 'Selective Disclosure',
        body: 'When a platform asks to verify you, you choose exactly which claims to share. For example, prove you\'re over 18 without revealing your actual birthdate.'),
      InfoSection(icon: Icons.lock, title: 'Security',
        body: 'Credentials are stored in your device\'s secure storage and bound to your hardware key. They cannot be copied to another device. You can remove them at any time.'),
    ],
  );

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(claimsProvider);
    final theme = Theme.of(context);

    return CustomScrollView(
      physics: const BouncingScrollPhysics(parent: AlwaysScrollableScrollPhysics()),
      slivers: [
        SliverAppBar.medium(
          title: const Text('Credentials'),
          actions: [IconButton(icon: const Icon(Icons.help_outline), onPressed: () => _showHelp(context))],
        ),
        state.when(
          data: (data) => data.credentials.isEmpty
              ? SliverFillRemaining(child: _EmptyState(theme: theme))
              : SliverPadding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                  sliver: SliverList.list(
                    children: data.credentials.map((cred) =>
                      _CredentialCard(credential: cred, permissions: data.permissions, ref: ref),
                    ).toList(),
                  ),
                ),
          loading: () => const SliverFillRemaining(child: Center(child: CircularProgressIndicator())),
          error: (e, _) => SliverFillRemaining(child: Center(child: Text('Error: $e'))),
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
          child: Icon(Icons.wallet_outlined, size: 40, color: theme.colorScheme.outline)),
        const SizedBox(height: 24),
        Text('No credentials yet', style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w600)),
        const SizedBox(height: 8),
        Text('Scan a QR code from an issuer to receive your first credential.',
          style: theme.textTheme.bodyMedium?.copyWith(color: theme.colorScheme.outline), textAlign: TextAlign.center),
      ],
    )));
  }
}

class _CredentialCard extends StatelessWidget {
  final StoredCredential credential;
  final List<Map<String, dynamic>> permissions;
  final WidgetRef ref;

  const _CredentialCard({required this.credential, required this.permissions, required this.ref});

  Color get _color {
    for (final entry in _credentialColors.entries) {
      if (credential.vct.contains(entry.key)) return entry.value;
    }
    return const Color(0xFF6366f1);
  }

  IconData get _icon {
    for (final entry in _credentialIcons.entries) {
      if (credential.vct.contains(entry.key)) return entry.value;
    }
    return Icons.badge;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isExpired = credential.isExpired;
    final color = isExpired ? theme.colorScheme.outline : _color;

    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Container(
        decoration: BoxDecoration(
          color: theme.cardTheme.color,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: const Color(0xFFe7e5e4)),
        ),
        clipBehavior: Clip.antiAlias,
        child: IntrinsicHeight(child: Row(children: [
          // Left color accent bar
          Container(width: 4, color: color),
          Expanded(child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Header row
              Row(children: [
                Container(
                  width: 44, height: 44,
                  decoration: BoxDecoration(color: color.withValues(alpha: 0.15), borderRadius: BorderRadius.circular(12)),
                  child: Icon(_icon, color: color, size: 24),
                ),
                const SizedBox(width: 14),
                Expanded(child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(credential.displayName.toUpperCase(),
                      style: GoogleFonts.spaceGrotesk(fontSize: 15, fontWeight: FontWeight.w700, letterSpacing: 0.5, color: color)),
                    const SizedBox(height: 2),
                    Row(children: [
                      _TrustBadge(issuerDID: credential.issuer),
                      const SizedBox(width: 6),
                      Flexible(child: Text(_issuerName(),
                        style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.outline),
                        overflow: TextOverflow.ellipsis)),
                    ]),
                  ],
                )),
                IconButton(
                  icon: Icon(Icons.info_outline, color: theme.colorScheme.outline),
                  onPressed: () => _showDetails(context),
                ),
              ]),

              const SizedBox(height: 16),

              // Claims
              ...credential.claims.map((c) {
                final claimValues = _extractClaimValues();
                final value = (c == 'email') ? claimValues['email'] as String? : null;
                return Padding(
                  padding: const EdgeInsets.only(bottom: 6),
                  child: Row(children: [
                    Icon(
                      isExpired ? Icons.remove_circle_outline :
                      Icons.check_circle,
                      size: 18,
                      color: isExpired ? theme.colorScheme.outline : Colors.green.shade600,
                    ),
                    const SizedBox(width: 10),
                    Expanded(child: Text(
                      value != null ? '${_claimDisplayName(c)}: $value' : _claimDisplayName(c),
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: isExpired ? theme.colorScheme.outline : null,
                      ),
                    )),
                  ]),
                );
              }),

              const SizedBox(height: 12),

              // Footer
              Row(children: [
                Icon(Icons.schedule, size: 14, color: theme.colorScheme.outline),
                const SizedBox(width: 6),
                Text(
                  isExpired ? 'Expired ${_fmtShort(credential.expiresAt)}' : 'Valid until ${_fmtShort(credential.expiresAt)}',
                  style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.outline),
                ),
              ]),
            ],
          ),
        )),
        ])),
      ),
    );
  }

  String _issuerName() {
    final iss = credential.issuer;
    if (iss.contains('idonce')) return 'idonce';
    if (iss.contains('bund')) return 'Bundesrepublik Deutschland';
    if (iss.contains('uni-berlin')) return 'TU Berlin';
    return iss.replaceAll('did:web:', '').replaceAll('%3A', ':');
  }

  /// Extracts claim values from the SD-JWT-VC disclosures.
  Map<String, dynamic> _extractClaimValues() {
    final values = <String, dynamic>{};
    try {
      final raw = credential.rawCredential;
      final trimmed = raw.endsWith('~') ? raw.substring(0, raw.length - 1) : raw;
      final parts = trimmed.split('~');
      for (var i = 1; i < parts.length; i++) {
        if (parts[i].isEmpty) continue;
        final bytes = base64Url.decode(base64Url.normalize(parts[i]));
        final arr = jsonDecode(utf8.decode(bytes)) as List;
        if (arr.length == 3 && arr[1] is String) {
          values[arr[1] as String] = arr[2];
        }
      }
    } catch (_) {}
    return values;
  }

  String _claimDisplayName(String claim) {
    final map = {
      'biometricConfirmed': 'Biometric Confirmed',
      'biometric_confirmed': 'Biometric Confirmed',
      'deviceBound': 'Device Bound',
      'device_bound': 'Device Bound',
      'attestationPlatform': 'Attestation Platform',
      'emailVerified': 'Email Verified',
      'email': 'Email Address',
    };
    return map[claim] ?? claim.replaceAll('_', ' ');
  }

  String _fmtShort(DateTime dt) {
    const m = ['Jan','Feb','Mar','Apr','May','Jun','Jul','Aug','Sep','Oct','Nov','Dec'];
    return '${m[dt.month - 1]} ${dt.day}, ${dt.year} · ${dt.hour.toString().padLeft(2,'0')}:${dt.minute.toString().padLeft(2,'0')}';
  }

  void _showDetails(BuildContext context) {
    final theme = Theme.of(context);
    final color = _color;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (context) => DraggableScrollableSheet(
        initialChildSize: 0.65,
        maxChildSize: 0.9,
        minChildSize: 0.4,
        expand: false,
        builder: (context, scrollController) => SingleChildScrollView(
          controller: scrollController,
          padding: const EdgeInsets.fromLTRB(24, 16, 24, 32),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Center(child: Container(width: 40, height: 4, decoration: BoxDecoration(
              color: theme.colorScheme.outline.withValues(alpha: 0.3), borderRadius: BorderRadius.circular(2)))),
            const SizedBox(height: 20),
            Text(credential.displayName, style: theme.textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.bold)),
            const SizedBox(height: 8),
            Row(children: [
              _TrustBadge(issuerDID: credential.issuer, showLabel: true),
              const SizedBox(width: 8),
              Flexible(child: Text('Issued by ${_issuerName()}',
                style: theme.textTheme.bodyMedium?.copyWith(color: theme.colorScheme.outline))),
            ]),

            const SizedBox(height: 20),
            Text('Claims', style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w600)),
            const SizedBox(height: 8),
            ...credential.claims.map((c) {
              final desc = _claimDescriptions[c];
              final claimValues = _extractClaimValues();
              final value = (c == 'email') ? claimValues['email'] as String? : null;
              return Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Icon(_claimIcons[c] ?? Icons.check, size: 18, color: color),
                  const SizedBox(width: 10),
                  Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(_claimDisplayName(c), style: theme.textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w500)),
                    if (value != null) Text(value, style: theme.textTheme.bodyMedium?.copyWith(color: theme.colorScheme.primary)),
                    if (desc != null) Text(desc, style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.outline, height: 1.4)),
                  ])),
                ]),
              );
            }),

            const Divider(height: 32),
            _Detail('Credential Type', credential.vct, theme),
            _Detail('Issuer', credential.issuer, theme),
            _Detail('Issued', _fmtFull(credential.issuedAt), theme),
            _Detail('Expires', _fmtFull(credential.expiresAt), theme),
            _Detail('Status', credential.isExpired ? 'Expired' : 'Active', theme),

            const SizedBox(height: 24),
            SizedBox(width: double.infinity, child: OutlinedButton.icon(
              onPressed: () {
                Navigator.pop(context);
                _confirmRevoke(context);
              },
              icon: Icon(Icons.delete_outline, size: 18, color: theme.colorScheme.error),
              label: Text('Remove Credential', style: TextStyle(color: theme.colorScheme.error)),
              style: OutlinedButton.styleFrom(side: BorderSide(color: theme.colorScheme.error.withValues(alpha: 0.5))),
            )),
          ]),
        ),
      ),
    );
  }

  String _fmtFull(DateTime dt) {
    const m = ['Jan','Feb','Mar','Apr','May','Jun','Jul','Aug','Sep','Oct','Nov','Dec'];
    return '${m[dt.month - 1]} ${dt.day}, ${dt.year} ${dt.hour.toString().padLeft(2,'0')}:${dt.minute.toString().padLeft(2,'0')}';
  }

  void _confirmRevoke(BuildContext context) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Remove Credential?'),
        content: const Text(
          'This will remove the credential from your device. '
          'Data already shared with platforms cannot be recalled.\n\n'
          'You can get a new credential by scanning the issuer\'s QR code again.',
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          FilledButton(
            onPressed: () async {
              Navigator.pop(ctx);
              await ref.read(credentialStoreProvider).remove(credential.id);
              ref.invalidate(claimsProvider);
            },
            style: FilledButton.styleFrom(backgroundColor: Theme.of(ctx).colorScheme.error),
            child: const Text('Remove'),
          ),
        ],
      ),
    );
  }
}

class _TrustBadge extends StatelessWidget {
  final String issuerDID;
  final bool showLabel;
  const _TrustBadge({required this.issuerDID, this.showLabel = false});

  @override
  Widget build(BuildContext context) {
    final trust = resolveIssuerTrust(issuerDID);
    final (icon, color, label) = switch (trust) {
      IssuerTrust.verified => (Icons.verified, const Color(0xFF22c55e), 'Verified Issuer'),
      IssuerTrust.community => (Icons.handshake, const Color(0xFF3b82f6), 'Community Issuer'),
      IssuerTrust.unknown => (Icons.help_outline, const Color(0xFFf59e0b), 'Unknown Issuer'),
    };

    if (!showLabel) {
      return Icon(icon, size: 14, color: color);
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(50),
        border: Border.all(color: color.withValues(alpha: 0.3)),
      ),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        Icon(icon, size: 13, color: color),
        const SizedBox(width: 4),
        Text(label, style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: color)),
      ]),
    );
  }
}

class _Detail extends StatelessWidget {
  final String label;
  final String value;
  final ThemeData theme;
  const _Detail(this.label, this.value, this.theme);
  @override
  Widget build(BuildContext context) {
    return Padding(padding: const EdgeInsets.only(bottom: 6), child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(width: 80, child: Text(label, style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.outline))),
        Expanded(child: Text(value, style: theme.textTheme.bodySmall?.copyWith(fontFamily: 'monospace', fontSize: 11))),
      ],
    ));
  }
}
