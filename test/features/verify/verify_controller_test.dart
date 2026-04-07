import 'package:flutter_test/flutter_test.dart';
import 'package:idonce_app/core/qr/qr_scanner.dart';

void main() {
  group('QR Challenge parsing integration', () {
    test('handles real-world challenge format', () {
      const rawQr =
          '{"nonce":"f47ac10b-58cc-4372-a567-0e02b2c3d479","platform":"forum.example.com","timestamp":1710410400}';
      final challenge = QrParser.parseChallenge(rawQr);

      expect(challenge, isNotNull);
      expect(challenge!.nonce, 'f47ac10b-58cc-4372-a567-0e02b2c3d479');
      expect(challenge.platform, 'forum.example.com');
    });

    test('rejects QR with extra fields gracefully', () {
      const rawQr =
          '{"nonce":"abc","platform":"test","timestamp":1710410400,"extra":"ignored"}';
      final challenge = QrParser.parseChallenge(rawQr);
      expect(challenge, isNotNull);
      expect(challenge!.nonce, 'abc');
    });

    test('rejects non-JSON QR codes', () {
      expect(QrParser.parseChallenge('https://example.com'), isNull);
      expect(QrParser.parseChallenge(''), isNull);
      expect(QrParser.parseChallenge('12345'), isNull);
    });
  });
}
