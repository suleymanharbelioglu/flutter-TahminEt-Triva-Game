import 'dart:async';

import 'package:ben_kimim/core/ads/ad_exit_tracker.dart';
import 'package:ben_kimim/core/ads/ad_load_backoff.dart';
import 'package:ben_kimim/core/ads/ad_policy.dart';
import 'package:ben_kimim/core/analytics/analytics_service.dart';
import 'package:ben_kimim/service_locator.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';

/// Rewarded reklamı önceden yükler; tam izlenince [onReward] çağrılır.
/// Yükleme hatasında [AdLoadBackoff] ile yeniden dener (5'te durur,
/// arka planda denemez).
class RewardedAdCache {
  RewardedAd? _ad;
  bool _loading = false;
  Timer? _retryTimer;
  int _failures = 0;

  /// Son yükleme hatası (`load_error_<kod>`); başarıda temizlenir.
  String? lastLoadError;

  bool get isReady => _ad != null;

  bool get isLoading => _loading;

  /// [timeout] dolana kadar reklamın hazır olmasını bekler.
  Future<bool> waitUntilReady(
    String adUnitId, {
    Duration timeout = const Duration(seconds: 5),
  }) async {
    if (isReady) return true;
    if (adUnitId.isEmpty) return false;

    // Kullanıcı reklam istedi: backoff beklemesini atla.
    preload(adUnitId, force: true);
    final deadline = DateTime.now().add(timeout);

    while (DateTime.now().isBefore(deadline)) {
      if (isReady) return true;
      await Future.delayed(const Duration(milliseconds: 100));
      if (!_loading && _ad == null) {
        preload(adUnitId);
      }
    }

    return isReady;
  }

  /// [force] backoff beklemesini iptal edip hemen dener.
  void preload(String adUnitId, {bool force = false}) {
    if (adUnitId.isEmpty) return;
    if (_loading || _ad != null) return;
    if (force) {
      _retryTimer?.cancel();
      _retryTimer = null;
    }
    if (_retryTimer != null) return;
    if (_failures >= AdLoadBackoff.delays.length) _failures = 0;

    _loading = true;
    RewardedAd.load(
      adUnitId: adUnitId,
      request: const AdRequest(),
      rewardedAdLoadCallback: RewardedAdLoadCallback(
        onAdLoaded: (ad) {
          _loading = false;
          ad.onPaidEvent = (_, valueMicros, __, currencyCode) {
            sl<AnalyticsService>().logAdImpression(
              format: 'rewarded',
              adUnitId: adUnitId,
              valueMicros: valueMicros,
              currencyCode: currencyCode,
            );
          };
          _ad = ad;
          _failures = 0;
          lastLoadError = null;
          if (kDebugMode) {
            debugPrint('Rewarded loaded: adUnitId=$adUnitId');
          }
        },
        onAdFailedToLoad: (error) {
          _loading = false;
          _failures++;
          lastLoadError = AdLoadBackoff.errorReason(error.code);
          if (kDebugMode) {
            debugPrint(
              'Rewarded preload failed #$_failures: adUnitId=$adUnitId code=${error.code} message=${error.message}',
            );
          }
          _scheduleRetry(adUnitId);
        },
      ),
    );
  }

  void _scheduleRetry(String adUnitId) {
    _retryTimer?.cancel();
    _retryTimer = null;
    final delay = AdLoadBackoff.delayAfter(_failures);
    if (delay == null) return;
    _retryTimer = Timer(delay, () {
      _retryTimer = null;
      final state = WidgetsBinding.instance.lifecycleState;
      if (state != null && state != AppLifecycleState.resumed) return;
      preload(adUnitId);
    });
  }

  /// Reklam hazırsa gösterir. Ödül kazanılırsa true döner.
  Future<bool> showIfReady({
    required VoidCallback onDone,
    required VoidCallback onReward,
    String placement = 'deck_unlock',
  }) async {
    final ad = _ad;
    if (ad == null) return false;

    _ad = null;
    _loading = false;

    final completer = Completer<bool>();
    var rewarded = false;
    var settled = false;

    void settle() {
      if (settled) return;
      settled = true;
      // Aralık reklam kapandığı andan sayılır.
      AdPolicy.markFullScreenAdShown();
      unawaited(AdExitTracker.markFinished());
      onDone();
      if (!completer.isCompleted) completer.complete(rewarded);
    }

    AdPolicy.markFullScreenAdShown();
    unawaited(
      AdExitTracker.markShowing(
        format: 'rewarded',
        placement: placement,
      ),
    );

    ad.fullScreenContentCallback = FullScreenContentCallback(
      onAdDismissedFullScreenContent: (a) {
        a.dispose();
        settle();
      },
      onAdFailedToShowFullScreenContent: (a, error) {
        if (kDebugMode) {
          debugPrint(
            'Rewarded failed to show: code=${error.code} message=${error.message}',
          );
        }
        a.dispose();
        settle();
      },
    );

    WidgetsBinding.instance.addPostFrameCallback((_) {
      try {
        ad.show(
          onUserEarnedReward: (_, __) {
            rewarded = true;
            onReward();
          },
        );
      } catch (_) {
        ad.dispose();
        settle();
      }
    });

    return completer.future;
  }

  void dispose() {
    _retryTimer?.cancel();
    _retryTimer = null;
    _ad?.dispose();
    _ad = null;
    _loading = false;
  }
}

class AppRewardedAds {
  AppRewardedAds._();

  static final deckUnlock = RewardedAdCache();
}
