class GrantedPermission {
  final String id;
  final String platform;
  final List<String> claims;
  final DateTime grantedAt;
  final DateTime? expiresAt;
  final bool revoked;

  const GrantedPermission({
    required this.id,
    required this.platform,
    required this.claims,
    required this.grantedAt,
    this.expiresAt,
    this.revoked = false,
  });

  bool get isExpired =>
      expiresAt != null && DateTime.now().isAfter(expiresAt!);

  bool get isActive => !revoked && !isExpired;

  Map<String, dynamic> toJson() => {
        'id': id,
        'platform': platform,
        'claims': claims,
        'granted_at': grantedAt.toIso8601String(),
        'expires_at': expiresAt?.toIso8601String(),
        'revoked': revoked,
      };

  factory GrantedPermission.fromJson(Map<String, dynamic> json) {
    return GrantedPermission(
      id: json['id'] as String,
      platform: json['platform'] as String,
      claims: (json['claims'] as List).cast<String>(),
      grantedAt: DateTime.parse(json['granted_at'] as String),
      expiresAt: json['expires_at'] != null
          ? DateTime.parse(json['expires_at'] as String)
          : null,
      revoked: json['revoked'] as bool? ?? false,
    );
  }
}
