import 'package:ben_kimim/core/ads/ad_load_backoff.dart';
import 'package:ben_kimim/core/ads/ad_policy.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('AdPolicy', () {
    final now = DateTime(2026, 1, 1, 12);

    setUp(AdPolicy.resetForTest);

    String? reason({
      bool isPremium = false,
      int completedGames = 2,
      bool adReady = true,
      DateTime? at,
    }) =>
        AdPolicy.blockReason(
          isPremium: isPremium,
          completedGames: completedGames,
          adReady: adReady,
          now: at ?? now,
          firstAfterGames: 1,
          minGapSec: 90,
        );

    test('VIP never sees interstitial', () {
      expect(reason(isPremium: true), 'premium');
    });

    test('first N games are ad-free', () {
      expect(reason(completedGames: 0), 'first_games');
      expect(reason(completedGames: 1), 'first_games');
      expect(reason(completedGames: 2), isNull);
    });

    test('min gap since last full-screen ad', () {
      AdPolicy.markFullScreenAdShown(now.subtract(const Duration(seconds: 30)));
      expect(reason(), 'min_gap');
      expect(reason(at: now.add(const Duration(seconds: 60))), isNull);
    });

    test('no ready ad means no show', () {
      expect(reason(adReady: false), 'not_ready');
    });

    test('canShowInterstitial mirrors blockReason', () {
      expect(
        AdPolicy.canShowInterstitial(
          isPremium: false,
          completedGames: 3,
          adReady: true,
          now: now,
          firstAfterGames: 1,
          minGapSec: 90,
        ),
        isTrue,
      );
    });
  });

  group('AdLoadBackoff', () {
    test('10 → 30 → 60 → 120 → 300 then stop', () {
      expect(
        [for (var i = 1; i <= 6; i++) AdLoadBackoff.delayAfter(i)?.inSeconds],
        [10, 30, 60, 120, 300, null],
      );
      expect(AdLoadBackoff.delayAfter(0), isNull);
    });

    test('error reason format', () {
      expect(AdLoadBackoff.errorReason(3), 'load_error_3');
    });
  });
}
