import 'package:ben_kimim/common/widget/ads/rewarded_ad_loading_page.dart';
import 'package:ben_kimim/core/ads/rewarded_ad_cache.dart';
import 'package:ben_kimim/core/analytics/analytics_service.dart';
import 'package:ben_kimim/core/configs/ads/admob_ids.dart';
import 'package:ben_kimim/service_locator.dart';
import 'package:flutter/material.dart';

/// Deste kilidi için rewarded reklam akışı.
class DeckRewardedAdHelper {
  DeckRewardedAdHelper._();

  static const Duration loadTimeout = Duration(seconds: 5);
  static const String _placement = 'deck_unlock';
  static const String _format = 'rewarded';

  /// Yükleme sayfası gösterir, reklam hazırsa oynatır.
  /// 5 sn içinde yüklenmezse ödül verilip true döner (devam edilebilir).
  static Future<bool> watchForDeckUnlock({
    required BuildContext context,
    required VoidCallback onReward,
    String? deckName,
  }) async {
    if (!context.mounted) return false;

    final cache = AppRewardedAds.deckUnlock;
    final analytics = sl<AnalyticsService>();
    cache.preload(AdMobIds.deckRewarded);

    final navigator = Navigator.of(context);
    navigator.push(
      PageRouteBuilder<void>(
        opaque: false,
        barrierDismissible: false,
        barrierColor: Colors.black.withOpacity(0.45),
        transitionDuration: Duration.zero,
        reverseTransitionDuration: Duration.zero,
        pageBuilder: (_, __, ___) => const RewardedAdLoadingPage(),
      ),
    );

    final ready = await cache.waitUntilReady(
      AdMobIds.deckRewarded,
      timeout: loadTimeout,
    );

    if (context.mounted) {
      navigator.pop();
    }

    if (ready) {
      await analytics.logAdsShown(format: _format, placement: _placement);
      final watched = await cache.showIfReady(
        onReward: onReward,
        onDone: () => cache.preload(AdMobIds.deckRewarded),
        placement: _placement,
      );
      await analytics.logRewardedAdWatched(
        placement: _placement,
        earnedReward: watched,
      );
      if (!watched) {
        await analytics.logAdsIncomplete(
          format: _format,
          placement: _placement,
          reason: 'closed_without_reward',
        );
        if (deckName != null && deckName.isNotEmpty) {
          await analytics.logDeckPlayBlocked(
            deckName: deckName,
            reason: 'closed_without_reward',
          );
        }
      }
      return watched;
    }

    // Reklam yüklenmezse oyunu kilitleme — grace.
    await analytics.logAdsFailed(
      format: _format,
      placement: _placement,
      reason: 'load_timeout',
    );
    await analytics.logRewardedAdSkipped(
      placement: _placement,
      reason: 'load_timeout',
    );
    onReward();
    cache.preload(AdMobIds.deckRewarded);
    return true;
  }

  /// VIP destede 1 deneme turu için rewarded. Reklam yoksa tur verilmez,
  /// "Şu an reklam yok" gösterilir. Ödül alınırsa true döner.
  static Future<bool> watchForVipTrial({
    required BuildContext context,
    required VoidCallback onReward,
    required String deckName,
  }) async {
    if (!context.mounted) return false;
    const placement = 'vip_trial';

    final cache = AppRewardedAds.deckUnlock;
    final analytics = sl<AnalyticsService>();
    final messenger = ScaffoldMessenger.maybeOf(context);

    final navigator = Navigator.of(context);
    navigator.push(
      PageRouteBuilder<void>(
        opaque: false,
        barrierDismissible: false,
        barrierColor: Colors.black.withValues(alpha: 0.45),
        transitionDuration: Duration.zero,
        reverseTransitionDuration: Duration.zero,
        pageBuilder: (_, __, ___) => const RewardedAdLoadingPage(),
      ),
    );

    final ready = await cache.waitUntilReady(
      AdMobIds.deckRewarded,
      timeout: loadTimeout,
    );

    if (context.mounted) {
      navigator.pop();
    }

    if (!ready) {
      await analytics.logAdsFailed(
        format: _format,
        placement: placement,
        reason: cache.lastLoadError ?? 'load_timeout',
      );
      messenger?.showSnackBar(
        const SnackBar(content: Text('Şu an reklam yok. Biraz sonra tekrar dene.')),
      );
      return false;
    }

    await analytics.logAdsShown(format: _format, placement: placement);
    final watched = await cache.showIfReady(
      onReward: onReward,
      onDone: () => cache.preload(AdMobIds.deckRewarded),
      placement: placement,
    );
    await analytics.logRewardedAdWatched(
      placement: placement,
      earnedReward: watched,
    );
    if (watched) {
      await analytics.logVipTrialStarted(deckName: deckName);
    } else {
      await analytics.logAdsIncomplete(
        format: _format,
        placement: placement,
        reason: 'closed_without_reward',
      );
    }
    return watched;
  }
}
