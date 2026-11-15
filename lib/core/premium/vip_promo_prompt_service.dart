import 'package:ben_kimim/common/widget/alert/vip_promo_dialog.dart';
import 'package:ben_kimim/core/analytics/analytics_service.dart';
import 'package:ben_kimim/core/config/remote_config_service.dart';
import 'package:ben_kimim/domain/rate_app/repository/rate_app_repository.dart';
import 'package:ben_kimim/presentation/premium/page/premium.dart';
import 'package:ben_kimim/service_locator.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Uzaktan ayarlı sayıda tamamlanmış oyundan sonra, kurulum başına bir kez VIP tanıtımı.
class VipPromoPromptService {
  VipPromoPromptService._();

  static const _shownKey = 'vip_promo_shown_once';

  /// Test için `true`: anasayfa her açılışında alert.
  /// Release / normal kullanım: `false` (yalnızca 2 oyun sonrası, bir kez).
  static const bool forceShowOnHomeForTesting = false;

  /// Bu açılışta promo gösterildiyse puan isteme atlanır.
  static bool shownThisSession = false;

  /// Anasayfaya gelince gösterim gecikmesi.
  static const Duration showDelay = Duration(seconds: 1);

  static Future<bool> shouldShow({required bool isPremium}) async {
    if (isPremium) return false;
    if (forceShowOnHomeForTesting) return true;

    final prefs = await SharedPreferences.getInstance();
    if (prefs.getBool(_shownKey) == true) return false;

    final games = await sl<RateAppRepository>().getGamesCompleted();
    return games >= RemoteConfigService.paywallPromoAfterGames;
  }

  static Future<void> markShown() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_shownKey, true);
  }

  /// Anasayfada; uygunsa dialog gösterir.
  /// `true` = dialog gösterildi.
  static Future<bool> maybeShow(
    BuildContext context, {
    required bool isPremium,
  }) async {
    final due = await shouldShow(isPremium: isPremium);
    if (!due || !context.mounted) return false;

    if (!forceShowOnHomeForTesting) {
      await markShown();
    }

    shownThisSession = true;

    sl<AnalyticsService>().logVipPromoShown(
      deckName: 'n/a',
      accessType: forceShowOnHomeForTesting
          ? 'home_test'
          : 'after_games',
    );

    if (!context.mounted) return true;

    final accepted = await VipPromoDialog.show(context);

    sl<AnalyticsService>().logVipPromoCta(
      deckName: 'n/a',
      accepted: accepted,
    );

    if (accepted && context.mounted) {
      await PremiumPage.showModal(context, source: 'promo');
    }

    return true;
  }
}
