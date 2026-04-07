import 'dart:convert';
import 'dart:developer';

class ChallengeData {
  final String nonce;
  final String platform;
  final int timestamp;
  final String? checkId;

  ChallengeData({
    required this.nonce,
    required this.platform,
    required this.timestamp,
    this.checkId,
  });

  factory ChallengeData.fromJson(Map<String, dynamic> json) {
    final nonce = json['nonce'];
    final platform = json['platform'];
    final timestamp = json['timestamp'];

    if (nonce is! String || platform is! String || timestamp is! int) {
      throw FormatException('Invalid challenge format');
    }

    return ChallengeData(
      nonce: nonce,
      platform: platform,
      timestamp: timestamp,
      checkId: json['check_id'] as String?,
    );
  }

  Map<String, dynamic> toJson() => {
        'nonce': nonce,
        'platform': platform,
        'timestamp': timestamp,
        if (checkId != null) 'check_id': checkId,
      };

  bool get isExpired {
    final now = DateTime.now().millisecondsSinceEpoch ~/ 1000;
    return (now - timestamp).abs() > 300; // 5 minute window
  }
}

/// Parsed OpenID4VP QR code data.
class OpenID4VPRequest {
  final String requestUri;
  final String? clientId;

  OpenID4VPRequest({required this.requestUri, this.clientId});
}

/// Parsed OpenID4VCI Credential Offer QR code data.
class CredentialOfferRequest {
  final String credentialOfferUri;

  CredentialOfferRequest({required this.credentialOfferUri});
}

class QrParser {
  /// Tries to parse a QR code as an OpenID4VCI Credential Offer.
  /// Format: openid-credential-offer://?credential_offer_uri=...
  static CredentialOfferRequest? parseCredentialOffer(String rawValue) {
    final trimmed = rawValue.trim();
    if (!trimmed.startsWith('openid-credential-offer://')) return null;
    try {
      final uri = Uri.parse(trimmed);
      final offerUri = uri.queryParameters['credential_offer_uri'];
      if (offerUri == null) {
        log('parseCredentialOffer: credential_offer_uri param missing', name: 'idonce.qr');
        return null;
      }
      log('parseCredentialOffer: success', name: 'idonce.qr');
      return CredentialOfferRequest(credentialOfferUri: offerUri);
    } catch (e) {
      log('parseCredentialOffer: parse error: $e', name: 'idonce.qr');
      return null;
    }
  }

  /// Tries to parse a QR code as an OpenID4VP authorization request.
  /// Format: openid4vp://authorize?request_uri=...&client_id=...
  static OpenID4VPRequest? parseOpenID4VP(String rawValue) {
    final trimmed = rawValue.trim();
    if (!trimmed.startsWith('openid4vp://')) return null;

    try {
      final uri = Uri.parse(trimmed);
      final requestUri = uri.queryParameters['request_uri'];
      if (requestUri == null) {
        log('parseOpenID4VP: request_uri param missing', name: 'idonce.qr');
        return null;
      }
      log('parseOpenID4VP: success, clientId=${uri.queryParameters['client_id']}', name: 'idonce.qr');
      return OpenID4VPRequest(
        requestUri: requestUri,
        clientId: uri.queryParameters['client_id'],
      );
    } catch (e) {
      log('parseOpenID4VP: parse error: $e', name: 'idonce.qr');
      return null;
    }
  }

  /// Tries to parse a QR code as a JSON challenge (legacy format).
  static ChallengeData? parseChallenge(String rawValue) {
    try {
      final json = jsonDecode(rawValue) as Map<String, dynamic>;
      if (!json.containsKey('nonce') ||
          !json.containsKey('platform') ||
          !json.containsKey('timestamp')) {
        log('parseChallenge: missing required fields', name: 'idonce.qr');
        return null;
      }
      log('parseChallenge: success, platform=${json['platform']}', name: 'idonce.qr');
      return ChallengeData.fromJson(json);
    } catch (e) {
      log('parseChallenge: parse error: $e', name: 'idonce.qr');
      return null;
    }
  }

  /// Parses any supported QR format. Returns the type and data.
  static QrResult parse(String rawValue) {
    final preview = rawValue.length > 100 ? rawValue.substring(0, 100) : rawValue;
    log('parse: rawValue=${preview}', name: 'idonce.qr');

    // Try Credential Offer first (issuance)
    final offer = parseCredentialOffer(rawValue);
    if (offer != null) {
      log('parse: detected type=credentialOffer', name: 'idonce.qr');
      return QrResult.credentialOffer(offer);
    }

    // Try OpenID4VP (presentation)
    final vp = parseOpenID4VP(rawValue);
    if (vp != null) {
      log('parse: detected type=openid4vp', name: 'idonce.qr');
      return QrResult.openid4vp(vp);
    }

    // Try JSON challenge (legacy)
    final challenge = parseChallenge(rawValue);
    if (challenge != null) {
      log('parse: detected type=challenge', name: 'idonce.qr');
      return QrResult.challenge(challenge);
    }

    log('parse: detected type=unknown', name: 'idonce.qr');
    return QrResult.unknown(rawValue);
  }
}

enum QrResultType { credentialOffer, openid4vp, challenge, unknown }

class QrResult {
  final QrResultType type;
  final CredentialOfferRequest? offerRequest;
  final OpenID4VPRequest? vpRequest;
  final ChallengeData? challengeData;
  final String? rawValue;

  QrResult._({required this.type, this.offerRequest, this.vpRequest, this.challengeData, this.rawValue});

  factory QrResult.credentialOffer(CredentialOfferRequest req) =>
      QrResult._(type: QrResultType.credentialOffer, offerRequest: req);

  factory QrResult.openid4vp(OpenID4VPRequest req) =>
      QrResult._(type: QrResultType.openid4vp, vpRequest: req);

  factory QrResult.challenge(ChallengeData data) =>
      QrResult._(type: QrResultType.challenge, challengeData: data);

  factory QrResult.unknown(String raw) =>
      QrResult._(type: QrResultType.unknown, rawValue: raw);
}
