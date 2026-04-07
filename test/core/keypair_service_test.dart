import 'package:flutter_test/flutter_test.dart';
import 'package:idonce_app/core/qr/qr_scanner.dart';

void main() {
  group('ChallengeData validation', () {
    test('challenge within 5 min window is not expired', () {
      final now = DateTime.now().millisecondsSinceEpoch ~/ 1000;
      final challenge = ChallengeData(
        nonce: 'test',
        platform: 'test',
        timestamp: now - 60, // 1 minute ago
      );
      expect(challenge.isExpired, false);
    });

    test('challenge older than 5 min is expired', () {
      final now = DateTime.now().millisecondsSinceEpoch ~/ 1000;
      final challenge = ChallengeData(
        nonce: 'test',
        platform: 'test',
        timestamp: now - 400, // ~6.5 minutes ago
      );
      expect(challenge.isExpired, true);
    });

    test('future timestamp within window is not expired', () {
      final now = DateTime.now().millisecondsSinceEpoch ~/ 1000;
      final challenge = ChallengeData(
        nonce: 'test',
        platform: 'test',
        timestamp: now + 60, // 1 minute in future
      );
      expect(challenge.isExpired, false);
    });
  });
}
