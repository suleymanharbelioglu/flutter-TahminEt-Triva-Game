import 'package:ben_kimim/core/config/remote_config_service.dart';

/// Interstitial ne zaman gösterilir: yalnızca oyun sonu, VIP değilse,
/// ilk N oyundan sonra, son tam ekran reklamdan en az X sn geçtiyse ve
/// reklam hazırsa. Rewarded gösterimi de aralığa sayılır.
class AdPolicy {
  AdPolicy._();

  static DateTime? _lastFullScreenAdAt;

  static DateTime? get lastFullScreenAdAt => _lastFullScreenAdAt;

  /// Interstitial veya rewarded tam ekran açıldığında ve kapandığında
  /// çağrılır; aralık son kapanıştan itibaren sayılır.
  static void markFullScreenAdShown([DateTime? at]) {
    _lastFullScreenAdAt = at ?? DateTime.now();
  }

  static void resetForTest() {
    _lastFullScreenAdAt = null;
  }

  /// Gösterilmemesinin nedeni; gösterilebilirse `null`.
  static String? blockReason({
    required bool isPremium,
    required int completedGames,
    required bool adReady,
    DateTime? now,
    int? firstAfterGames,
    int? minGapSec,
  }) {
    if (isPremium) return 'premium';
    final threshold =
        firstAfterGames ?? RemoteConfigService.firstInterstitialAfterGames;
    if (completedGames <= threshold) return 'first_games';
    final gap = minGapSec ?? RemoteConfigService.interstitialMinGapSec;
    final last = _lastFullScreenAdAt;
    if (last != null &&
        (now ?? DateTime.now()).difference(last) < Duration(seconds: gap)) {
      return 'min_gap';
    }
    if (!adReady) return 'not_ready';
    return null;
  }

  static bool canShowInterstitial({
    required bool isPremium,
    required int completedGames,
    required bool adReady,
    DateTime? now,
    int? firstAfterGames,
    int? minGapSec,
  }) =>
      blockReason(
        isPremium: isPremium,
        completedGames: completedGames,
        adReady: adReady,
        now: now,
        firstAfterGames: firstAfterGames,
        minGapSec: minGapSec,
      ) ==
      null;
}
