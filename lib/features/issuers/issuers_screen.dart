import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../core/credentials/credential_store.dart';
import '../../core/credentials/trusted_issuers.dart';
import '../../shared/widgets/info_sheet.dart';
import '../claims/claims_screen.dart';

final _issuersCredProvider = FutureProvider.autoDispose<Set<String>>((ref) async {
  // Depend on claimsProvider so we refresh when credentials change
  ref.watch(claimsProvider);
  final creds = await ref.read(credentialStoreProvider).getAll();
  return creds.map((c) => c.vct).toSet();
});

class IssuersScreen extends ConsumerWidget {
  const IssuersScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final storedState = ref.watch(_issuersCredProvider);
    final storedVCTs = storedState.valueOrNull ?? <String>{};

    return CustomScrollView(
            physics: const BouncingScrollPhysics(parent: AlwaysScrollableScrollPhysics()),
            slivers: [
              SliverAppBar.medium(
                title: const Text('Issuers'),
                actions: [IconButton(icon: const Icon(Icons.help_outline), onPressed: () => showInfoSheet(context,
                  title: 'About Issuers',
                  sections: const [
                    InfoSection(icon: Icons.account_balance, title: 'What is an Issuer?',
                      body: 'An issuer is an organization that creates and signs digital credentials. Just like a government issues an ID card, a digital issuer creates verifiable credentials for your wallet.'),
                    InfoSection(icon: Icons.verified_user, title: 'idonce Issuer',
                      body: 'idonce is the default issuer for Human Verification credentials. It confirms that a real person with biometric authentication is using this device.'),
                    InfoSection(icon: Icons.public, title: 'Other Issuers',
                      body: 'In the future, governments, universities, and companies will issue credentials using the same eIDAS 2.0 standard. You\'ll be able to add them by scanning their QR code.'),
                    InfoSection(icon: Icons.qr_code_scanner, title: 'How to add an Issuer',
                      body: 'Tap on a connected issuer to refresh your credential, or scan a QR code from any eIDAS-compatible issuer to receive a new credential.'),
                  ],
                ))],
              ),
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                sliver: SliverList.list(children: [
              // Issuers
              Text('ISSUERS', style: GoogleFonts.spaceGrotesk(fontSize: 12, fontWeight: FontWeight.w700, letterSpacing: 1.5, color: theme.colorScheme.outline)),
              const SizedBox(height: 8),
              _IssuerCard(
                name: 'idonce',
                description: 'Human Verification — biometric proof of presence',
                icon: Icons.verified_user,
                color: const Color(0xFF8b5cf6),
                trust: IssuerTrust.verified,
                hasCredential: storedVCTs.contains('https://idonce.com/credentials/HumanVerification/v1'),
                enabled: true,
                onTap: () => context.push('/initial-credential'),
              ),
              _IssuerCard(
                name: 'idonce',
                description: 'Email Verification — verified email address',
                icon: Icons.mark_email_read,
                color: const Color(0xFF3b82f6),
                trust: IssuerTrust.verified,
                hasCredential: storedVCTs.contains('https://idonce.com/credentials/EmailVerification/v1'),
                enabled: true,
                onTap: () => context.push('/email-verification'),
              ),

              const SizedBox(height: 24),
              FilledButton.tonalIcon(
                onPressed: () => context.push('/scan'),
                icon: const Icon(Icons.qr_code_scanner),
                label: const Text('Add Custom Issuer'),
                style: FilledButton.styleFrom(
                  minimumSize: const Size(double.infinity, 48),
                ),
              ),

              const SizedBox(height: 24),
              // eIDAS banner
              _EidasBanner(),
            ]),
              ),
            ],
    );
  }
}

class _EidasBanner extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerLow,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(children: [
            Icon(Icons.public, color: theme.colorScheme.primary),
            const SizedBox(width: 10),
            Expanded(child: Text('eIDAS 2.0 COMPATIBLE', style: GoogleFonts.spaceGrotesk(fontSize: 14, fontWeight: FontWeight.w700, letterSpacing: 0.5))),
          ]),
          const SizedBox(height: 8),
          Text(
            'idonce uses the same credential format as the upcoming EU Digital Identity Wallet. '
            'Any eIDAS-compatible issuer can provide credentials to your idonce app.',
            style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant, height: 1.4),
          ),
          const SizedBox(height: 12),
          OutlinedButton.icon(
            onPressed: () => _showEidasInfo(context),
            icon: const Icon(Icons.info_outline, size: 16),
            label: const Text('Learn More'),
            style: OutlinedButton.styleFrom(visualDensity: VisualDensity.compact),
          ),
        ],
      ),
    );
  }

  void _showEidasInfo(BuildContext context) {
    final theme = Theme.of(context);
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (context) => DraggableScrollableSheet(
        initialChildSize: 0.7,
        maxChildSize: 0.9,
        minChildSize: 0.4,
        expand: false,
        builder: (context, scrollController) => SingleChildScrollView(
          controller: scrollController,
          padding: const EdgeInsets.fromLTRB(24, 16, 24, 32),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Center(child: Container(width: 40, height: 4, decoration: BoxDecoration(
              color: theme.colorScheme.outline.withValues(alpha: 0.3), borderRadius: BorderRadius.circular(2)))),
            const SizedBox(height: 24),
            Text('eIDAS 2.0 & idonce', style: theme.textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.bold)),
            const SizedBox(height: 16),

            _InfoSection(
              icon: Icons.account_balance,
              title: 'What is eIDAS 2.0?',
              body: 'The European Digital Identity Regulation (eIDAS 2.0) establishes a framework for digital identity across all EU member states. '
                    'Starting in 2026/2027, every EU citizen will have access to a digital identity wallet for storing credentials like ID cards, '
                    'driver\'s licenses, and diplomas.',
            ),
            _InfoSection(
              icon: Icons.badge,
              title: 'SD-JWT-VC Format',
              body: 'idonce uses SD-JWT-VC (Selective Disclosure JWT Verifiable Credential) — the mandatory credential format for eIDAS 2.0. '
                    'This means any eIDAS-compatible service can verify idonce credentials, and idonce can store credentials from any eIDAS issuer.',
            ),
            _InfoSection(
              icon: Icons.swap_horiz,
              title: 'OpenID4VP & OpenID4VCI',
              body: 'Credential issuance (getting credentials) uses OpenID4VCI. '
                    'Credential presentation (showing credentials) uses OpenID4VP. '
                    'These are the standard protocols chosen by the EU for wallet interoperability.',
            ),
            _InfoSection(
              icon: Icons.visibility_off,
              title: 'Selective Disclosure',
              body: 'You control exactly which claims are shared. For example, you can prove you are over 18 without revealing your birthdate, '
                    'or prove you have a driver\'s license without sharing your address.',
            ),
            _InfoSection(
              icon: Icons.lock_outline,
              title: 'How idonce Fits In',
              body: 'idonce is not an identity wallet — it\'s a human verification tool. '
                    'eIDAS answers "Who are you?" — idonce answers "Are you really here, right now?" '
                    'By using the same standards, idonce is ready for the EU digital identity ecosystem from day one.',
            ),
            const SizedBox(height: 16),
            SizedBox(width: double.infinity, child: FilledButton(
              onPressed: () => Navigator.pop(context), child: const Text('Got it'))),
          ]),
        ),
      ),
    );
  }
}

class _InfoSection extends StatelessWidget {
  final IconData icon;
  final String title;
  final String body;
  const _InfoSection({required this.icon, required this.title, required this.body});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 20),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Icon(icon, size: 22, color: theme.colorScheme.primary),
        const SizedBox(width: 12),
        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(title, style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w600)),
          const SizedBox(height: 4),
          Text(body, style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant, height: 1.5)),
        ])),
      ]),
    );
  }
}

class _IssuerCard extends StatelessWidget {
  final String name;
  final String description;
  final IconData icon;
  final Color color;
  final IssuerTrust trust;
  final bool hasCredential;
  final bool enabled;
  final VoidCallback? onTap;

  const _IssuerCard({
    required this.name, required this.description, required this.icon,
    required this.color, required this.trust, required this.hasCredential,
    required this.enabled, this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final opacity = enabled ? 1.0 : 0.5;

    final (trustIcon, trustColor) = switch (trust) {
      IssuerTrust.verified => (Icons.verified, const Color(0xFF22c55e)),
      IssuerTrust.community => (Icons.handshake, const Color(0xFF3b82f6)),
      IssuerTrust.unknown => (Icons.help_outline, const Color(0xFFf59e0b)),
    };

    return Opacity(
      opacity: opacity,
      child: Card(
        margin: const EdgeInsets.only(bottom: 8),
        child: ListTile(
          onTap: enabled ? onTap : null,
          leading: Container(
            width: 44, height: 44,
            decoration: BoxDecoration(color: color.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(10)),
            child: Icon(icon, color: color, size: 24),
          ),
          title: Row(children: [
            Text(name, style: theme.textTheme.bodyLarge?.copyWith(fontWeight: FontWeight.w500)),
            const SizedBox(width: 6),
            Icon(trustIcon, size: 16, color: trustColor),
          ]),
          subtitle: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const SizedBox(height: 2),
            Text(description, style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.outline)),
            const SizedBox(height: 6),
            if (hasCredential)
              Row(children: [
                Icon(Icons.check_circle, size: 14, color: Colors.green.shade600),
                const SizedBox(width: 4),
                Text('Credential stored', style: theme.textTheme.labelSmall?.copyWith(color: Colors.green.shade600)),
              ])
            else if (!enabled)
              Text('Available when issuer goes live', style: theme.textTheme.labelSmall?.copyWith(color: theme.colorScheme.outline))
            else
              Text('Not yet connected', style: theme.textTheme.labelSmall?.copyWith(color: theme.colorScheme.outline)),
          ]),
          isThreeLine: true,
          trailing: enabled
              ? Icon(hasCredential ? Icons.refresh : Icons.download, color: color, size: 20)
              : null,
        ),
      ),
    );
  }
}
