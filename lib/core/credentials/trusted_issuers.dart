// Trusted issuer registry — controls how the wallet displays credentials.
// Verifiers make the ultimate trust decision via did:web resolution.

enum IssuerTrust { verified, community, unknown }

class TrustedIssuer {
  final String name;
  final String didPattern; // matched against credential.issuer
  final IssuerTrust trust;
  final String? description;

  const TrustedIssuer({
    required this.name,
    required this.didPattern,
    required this.trust,
    this.description,
  });
}

const trustedIssuers = <TrustedIssuer>[
  TrustedIssuer(
    name: 'idonce',
    didPattern: 'idonce.com',
    trust: IssuerTrust.verified,
    description: 'Official idonce issuer',
  ),
  TrustedIssuer(
    name: 'idonce (dev)',
    didPattern: 'localhost',
    trust: IssuerTrust.verified,
    description: 'Local development issuer',
  ),
];

/// Resolve trust level for a credential issuer DID.
IssuerTrust resolveIssuerTrust(String issuerDID) {
  for (final issuer in trustedIssuers) {
    if (issuerDID.contains(issuer.didPattern)) {
      return issuer.trust;
    }
  }
  return IssuerTrust.unknown;
}

/// Get the trusted issuer entry, if any.
TrustedIssuer? findTrustedIssuer(String issuerDID) {
  for (final issuer in trustedIssuers) {
    if (issuerDID.contains(issuer.didPattern)) {
      return issuer;
    }
  }
  return null;
}
