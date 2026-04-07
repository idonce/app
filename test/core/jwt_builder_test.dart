import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:idonce_app/core/qr/qr_scanner.dart';

void main() {
  group('QrParser', () {
    test('parses valid challenge QR', () {
      final now = DateTime.now().millisecondsSinceEpoch ~/ 1000;
      final json = '{"nonce":"abc123","platform":"forum.xyz","timestamp":$now}';
      final challenge = QrParser.parseChallenge(json);

      expect(challenge, isNotNull);
      expect(challenge!.nonce, 'abc123');
      expect(challenge.platform, 'forum.xyz');
      expect(challenge.timestamp, now);
      expect(challenge.isExpired, false);
    });

    test('returns null for invalid JSON', () {
      expect(QrParser.parseChallenge('not json'), isNull);
    });

    test('returns null for missing nonce', () {
      expect(QrParser.parseChallenge('{"platform":"test"}'), isNull);
    });

    test('returns null for missing platform', () {
      expect(QrParser.parseChallenge('{"nonce":"abc"}'), isNull);
    });

    test('detects expired challenge', () {
      final old = DateTime.now()
              .subtract(const Duration(minutes: 10))
              .millisecondsSinceEpoch ~/
          1000;
      final json = '{"nonce":"abc","platform":"test","timestamp":$old}';
      final challenge = QrParser.parseChallenge(json);

      expect(challenge, isNotNull);
      expect(challenge!.isExpired, true);
    });

    test('accepts recent challenge', () {
      final recent = DateTime.now()
              .subtract(const Duration(minutes: 2))
              .millisecondsSinceEpoch ~/
          1000;
      final json = '{"nonce":"abc","platform":"test","timestamp":$recent}';
      final challenge = QrParser.parseChallenge(json);

      expect(challenge, isNotNull);
      expect(challenge!.isExpired, false);
    });
  });

  group('ChallengeData', () {
    test('serializes to JSON correctly', () {
      final challenge = ChallengeData(
        nonce: 'test-nonce',
        platform: 'test-platform',
        timestamp: 1710410400,
      );

      final json = challenge.toJson();
      expect(json['nonce'], 'test-nonce');
      expect(json['platform'], 'test-platform');
      expect(json['timestamp'], 1710410400);
    });

    test('round-trips through JSON', () {
      final original = ChallengeData(
        nonce: 'round-trip',
        platform: 'test.com',
        timestamp: 1710410400,
      );

      final jsonStr = jsonEncode(original.toJson());
      final decoded = ChallengeData.fromJson(
        jsonDecode(jsonStr) as Map<String, dynamic>,
      );

      expect(decoded.nonce, original.nonce);
      expect(decoded.platform, original.platform);
      expect(decoded.timestamp, original.timestamp);
    });
  });
}
