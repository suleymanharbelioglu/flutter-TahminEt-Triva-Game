import 'package:firebase_remote_config/firebase_remote_config.dart';
import 'package:flutter/foundation.dart';

/// Reklam / paywall ayarları. Varsayılanlar kodda; Firebase'den gelen değer
/// varsa onu kullanır. Fetch splash işleriyle paralel, en fazla [fetchTimeout].
class RemoteConfigService {
  RemoteConfigService._();

  static const Duration fetchTimeout = Duration(seconds: 3);

  static const String firstInterstitialAfterGamesKey =
      'ads_first_interstitial_after_games';
  static const String interstitialMinGapSecKey = 'ads_interstitial_min_gap_sec';
  static const String paywallPromoAfterGamesKey = 'paywall_promo_after_games';
  static const String vipTrialRewardedEnabledKey = 'vip_trial_rewarded_enabled';

  static const Map<String, Object> defaults = {
    firstInterstitialAfterGamesKey: 1,
    interstitialMinGapSecKey: 90,
    paywallPromoAfterGamesKey: 2,
    vipTrialRewardedEnabledKey: true,
  };

  static FirebaseRemoteConfig? _rc;

  /// Hata veya zaman aşımında sessizce varsayılanlarla devam eder.
  static Future<void> init() async {
    try {
      final rc = FirebaseRemoteConfig.instance;
      _rc = rc;
      await rc.setConfigSettings(
        RemoteConfigSettings(
          fetchTimeout: fetchTimeout,
          minimumFetchInterval:
              kDebugMode ? Duration.zero : const Duration(hours: 1),
        ),
      );
      await rc.setDefaults(defaults);
      await rc.fetchAndActivate().timeout(fetchTimeout);
    } catch (e) {
      if (kDebugMode) debugPrint('RemoteConfig: fetch skipped ($e)');
    }
  }

  static int _int(String key) {
    try {
      final rc = _rc;
      if (rc != null) return rc.getInt(key);
    } catch (_) {}
    return defaults[key] as int;
  }

  static bool _bool(String key) {
    try {
      final rc = _rc;
      if (rc != null) return rc.getBool(key);
    } catch (_) {}
    return defaults[key] as bool;
  }

  static int get firstInterstitialAfterGames =>
      _int(firstInterstitialAfterGamesKey);

  static int get interstitialMinGapSec => _int(interstitialMinGapSecKey);

  static int get paywallPromoAfterGames => _int(paywallPromoAfterGamesKey);

  static bool get vipTrialRewardedEnabled => _bool(vipTrialRewardedEnabledKey);
}
