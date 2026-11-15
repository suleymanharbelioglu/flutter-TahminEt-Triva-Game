import 'dart:async';
import 'package:ben_kimim/common/widget/ads/ad_watch_icon.dart';
import 'package:ben_kimim/common/navigator/app_navigator.dart';
import 'package:ben_kimim/core/ads/ad_policy.dart';
import 'package:ben_kimim/core/ads/deck_rewarded_ad_helper.dart';
import 'package:ben_kimim/core/ads/interstitial_ad_cache.dart';
import 'package:ben_kimim/core/analytics/analytics_service.dart';
import 'package:ben_kimim/core/configs/ads/admob_ids.dart';
import 'package:ben_kimim/core/configs/theme/app_color.dart';
import 'package:ben_kimim/data/card/model/card_result.dart';
import 'package:ben_kimim/domain/deck/policy/deck_play_access.dart';
import 'package:ben_kimim/domain/rate_app/repository/rate_app_repository.dart';
import 'package:ben_kimim/presentation/bottom_nav/bloc/bottom_nav_cubit.dart';
import 'package:ben_kimim/presentation/bottom_nav/page/bottom_nav.dart';
import 'package:ben_kimim/presentation/game/bloc/current_deck_cubit.dart';
import 'package:ben_kimim/presentation/game/bloc/current_name_cubit.dart';
import 'package:ben_kimim/presentation/game/bloc/deck_play_credits_cubit.dart';
import 'package:ben_kimim/presentation/game/bloc/score_cubit.dart';
import 'package:ben_kimim/presentation/game_result/bloc/result_cubit.dart';
import 'package:ben_kimim/presentation/no_internet/page/no_internet.dart';
import 'package:ben_kimim/presentation/phone_to_forhead/page/phone_to_forhead.dart';
import 'package:ben_kimim/presentation/no_internet/bloc/internet_connection_cubit.dart';
import 'package:ben_kimim/presentation/no_internet/bloc/internet_connection_state.dart';
import 'package:ben_kimim/presentation/premium/bloc/is_user_premium_cubit.dart';
import 'package:ben_kimim/presentation/premium/page/premium.dart';
import 'package:ben_kimim/service_locator.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';

class GameResultPage extends StatefulWidget {
  const GameResultPage({super.key});

  @override
  State<GameResultPage> createState() => _GameResultPageState();
}

class _GameResultPageState extends State<GameResultPage> {
  final ScrollController _scrollController = ScrollController();
  double _scrollPosition = 0.0;
  double _scrollMax = 1.0;
  bool _isShowingRewarded = false;
  bool _exitAdHandled = false;
  bool _exiting = false;

  static const String _interstitialPlacement = 'game_end';

  @override
  void initState() {
    super.initState();
    SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);

    _scrollController.addListener(_onScroll);
    sl<AnalyticsService>().logScreenView(screenName: 'game_result');
  }

  Widget _withInternetListener(Widget child) {
    return BlocListener<InternetConnectionCubit, InternetConnectionState>(
      listener: (context, state) {
        if (state is InternetDisConnected) {
          Navigator.of(context).push(
            PageRouteBuilder(
              opaque: false,
              barrierColor: Colors.black.withOpacity(0.3),
              pageBuilder: (_, __, ___) => const NoInternetPage(),
              transitionsBuilder: (_, animation, __, child) {
                return FadeTransition(opacity: animation, child: child);
              },
            ),
          );
        }
      },
      child: child,
    );
  }

  /// Oyun sonu interstitial'ı: yalnızca bu sayfadan çıkarken, [AdPolicy]
  /// izin verirse ve reklam hazırsa. Sayfa başına en fazla bir kez.
  Future<void> _maybeShowExitInterstitial() async {
    if (_exitAdHandled) return;
    _exitAdHandled = true;

    final isPremium = context.read<IsUserPremiumCubit>().state;
    if (isPremium) return;

    final cache = AppInterstitials.gameEnd;
    final adUnitId = AdMobIds.gameEndInterstitial;
    final analytics = sl<AnalyticsService>();
    cache.dropIfStale();

    final games = await sl<RateAppRepository>().getGamesCompleted();
    final reason = AdPolicy.blockReason(
      isPremium: isPremium,
      completedGames: games,
      adReady: cache.isReady,
    );
    if (reason != null) {
      if (reason == 'not_ready') {
        analytics.logInterstitialFailed(
          placement: _interstitialPlacement,
          reason: cache.lastLoadError ?? 'not_ready',
        );
      }
      cache.preload(adUnitId);
      return;
    }

    final shown = await cache.showAndAwait(
      placement: _interstitialPlacement,
      onDone: () => cache.preload(adUnitId),
    );
    if (shown) {
      analytics.logInterstitialShown(placement: _interstitialPlacement);
    } else {
      analytics.logInterstitialFailed(
        placement: _interstitialPlacement,
        reason: 'show_failed',
      );
    }
  }

  Future<void> _exitToHome() async {
    if (_exiting) return;
    _exiting = true;
    await _maybeShowExitInterstitial();
    if (!mounted) return;
    _navigateToHome(context);
  }

  void _navigateToGamePage() =>
      AppNavigator.pushReplacement(context, PhoneToForeheadPage());

  void _navigateToHome(BuildContext context) {
    _resetCubits(context);
    // VIP / rate prompt anasayfada (desteler) görünsün.
    context.read<BottomNavCubit>().resetToHome();
    Navigator.pushReplacement(
        context,
        MaterialPageRoute(
          builder: (_) => const BottomNavPage(showRatePrompt: true),
        ));
  }

  void _resetCubits(BuildContext context) {
    context.read<CurrentNameCubit>().reset();
    context.read<ScoreCubit>().reset();
    context.read<ResultCubit>().reset();
  }

  DeckPlayAccess _playAccess(BuildContext context) {
    final deck = context.read<CurrentDeckCubit>().state;
    if (deck == null) return DeckPlayAccess.canPlay;
    return DeckPlayAccessPolicy.resolve(
      userIsPremium: context.read<IsUserPremiumCubit>().state,
      deckIsPremium: deck.isPremium,
      deckIsAdDeck: deck.isAdDeck,
      hasCredits:
          context.read<DeckPlayCreditsCubit>().hasCredits(deck.deckName),
    );
  }

  Future<void> _onPlayAgainPressed(BuildContext context) async {
    if (_isShowingRewarded) return;

    final deck = context.read<CurrentDeckCubit>().state;
    sl<AnalyticsService>().logPlayAgain(
      deckName: deck?.deckName ?? 'unknown',
      category: (deck?.categoryNameList.isNotEmpty ?? false)
          ? deck!.categoryNameList.first
          : 'unknown',
    );

    // VIP deste deneme turu bitti: tekrar oynamak yerine paywall.
    if (_playAccess(context) == DeckPlayAccess.showVip) {
      await PremiumPage.showModal(context, source: 'vip_trial_result');
      return;
    }

    if (_playAccess(context) == DeckPlayAccess.watchRewarded) {
      setState(() => _isShowingRewarded = true);

      final currentDeck = context.read<CurrentDeckCubit>().state!;
      final creditsCubit = context.read<DeckPlayCreditsCubit>();
      final rewarded = await DeckRewardedAdHelper.watchForDeckUnlock(
        context: context,
        onReward: () => creditsCubit.grantCredits(currentDeck.deckName),
        deckName: currentDeck.deckName,
      );

      if (!mounted) return;
      setState(() => _isShowingRewarded = false);

      if (!rewarded) return;
    }

    if (_exiting) return;
    _exiting = true;
    await _maybeShowExitInterstitial();
    if (!mounted) return;
    _navigateToGamePage();
    if (!context.mounted) return;
    _resetCubits(context);
  }

  void _onScroll() {
    if (!_scrollController.hasClients) return;
    setState(() {
      _scrollPosition = _scrollController.offset;
      _scrollMax = _scrollController.position.maxScrollExtent == 0
          ? 1
          : _scrollController.position.maxScrollExtent;
    });
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return WillPopScope(
      onWillPop: () async {
        _exitToHome();
        return false;
      },
      child: _withInternetListener(
        Scaffold(
          backgroundColor: AppColors.primary,
          body: SafeArea(
            child: BlocBuilder<ResultCubit, List<CardResultModel>>(
              builder: (context, resultList) {
                final correctCount =
                    resultList.where((r) => r.isCorrect).length;
                return Column(
                  children: [
                    _buildTopBar(context),
                    _buildHeader(correctCount),
                    SizedBox(height: 8.h),
                    Expanded(child: _buildScrollableResultList(resultList)),
                    _buildPlayAgainButton(context),
                    const BannerContainer(),
                  ],
                );
              },
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildTopBar(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: EdgeInsets.symmetric(horizontal: 12.h, vertical: 12.h),
      color: AppColors.primary,
      child: Row(
        children: [
          IconButton(
            onPressed: _exitToHome,
            icon: Icon(Icons.arrow_back, color: Colors.white, size: 28.sp),
          ),
          const Spacer(),
        ],
      ),
    );
  }

  Widget _buildHeader(int correctCount) {
    return Padding(
      padding: EdgeInsets.only(bottom: 10.h),
      child: Text(
        "Toplam $correctCount kelime bildin!",
        textAlign: TextAlign.center,
        style: TextStyle(
            color: Colors.white, fontSize: 26.sp, fontWeight: FontWeight.w900),
      ),
    );
  }

  Widget _buildScrollableResultList(List<CardResultModel> resultList) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final trackHeight = constraints.maxHeight;
        final thumbHeight =
            trackHeight * (trackHeight / (_scrollMax + trackHeight));
        final thumbTop =
            (_scrollPosition / _scrollMax) * (trackHeight - thumbHeight);

        return Stack(
          children: [
            ListView.builder(
              controller: _scrollController,
              padding: EdgeInsets.symmetric(horizontal: 24.w, vertical: 10.h),
              itemCount: resultList.length,
              itemBuilder: (context, index) =>
                  _ResultListItem(result: resultList[index]),
            ),
            Positioned(
              right: 10.w,
              top: thumbTop.isNaN ? 0 : thumbTop,
              child: Container(
                width: 3.w,
                height: thumbHeight,
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(4.r),
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _buildPlayAgainButton(BuildContext context) {
    return BlocBuilder<DeckPlayCreditsCubit, Map<String, int>>(
      builder: (context, _) {
        final access = _playAccess(context);
        final needsAd = access == DeckPlayAccess.watchRewarded;
        final label = access == DeckPlayAccess.showVip
            ? 'Tüm desteleri aç'
            : needsAd
                ? 'Reklam İzle Oyna'
                : 'Tekrar Oyna';

        return Padding(
          padding: EdgeInsets.all(16.r),
          child: SizedBox(
            height: 56.h,
            width: double.infinity,
            child: ElevatedButton(
              onPressed:
                  _isShowingRewarded ? null : () => _onPlayAgainPressed(context),
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.secondary,
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12.r)),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  if (needsAd) ...[
                    AdWatchIconButton(size: 24.sp),
                    SizedBox(width: 8.w),
                  ],
                  Text(
                    label,
                    style: TextStyle(
                        color: Colors.white,
                        fontSize: 20.sp,
                        fontWeight: FontWeight.bold),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

class _ResultListItem extends StatelessWidget {
  final CardResultModel result;
  const _ResultListItem({required this.result});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.symmetric(vertical: 10.h),
      child: Center(
        child: Text(
          result.word,
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 30.sp,
            fontWeight: result.isCorrect ? FontWeight.w900 : FontWeight.w600,
            color: result.isCorrect ? Colors.white : Colors.black87,
          ),
        ),
      ),
    );
  }
}

class BannerContainer extends StatefulWidget {
  const BannerContainer({super.key});

  @override
  State<BannerContainer> createState() => _BannerContainerState();
}

class _BannerContainerState extends State<BannerContainer>
    with WidgetsBindingObserver {
  static const int _maxLoadAttempts = 3;
  static const List<int> _retrySeconds = [15, 30, 60];

  BannerAd? _bannerAd;
  bool _isAdLoaded = false;
  bool _isLoading = false;
  AdSize? _adSize;
  int _attempt = 0;
  Timer? _retryTimer;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!context.read<IsUserPremiumCubit>().state) {
        _loadBanner();
      }
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      if (!_isAdLoaded && _attempt >= _maxLoadAttempts) {
        _attempt = 0;
      }
      if (!_isAdLoaded &&
          mounted &&
          !context.read<IsUserPremiumCubit>().state) {
        _loadBanner();
      }
    }
  }

  void _scheduleRetry() {
    _retryTimer?.cancel();
    if (_attempt >= _maxLoadAttempts) {
      if (kDebugMode) {
        debugPrint('BannerAd(gameResult): stop retry after $_attempt fails');
      }
      return;
    }
    final index = (_attempt - 1).clamp(0, _retrySeconds.length - 1);
    final seconds = _retrySeconds[index];
    _retryTimer = Timer(Duration(seconds: seconds), _loadBanner);
  }

  Future<void> _loadBanner() async {
    if (!mounted) return;
    if (context.read<IsUserPremiumCubit>().state) return;
    if (_isLoading) return;
    if (_retryTimer != null && _retryTimer!.isActive) return;
    if (_attempt >= _maxLoadAttempts) return;

    _retryTimer?.cancel();
    _retryTimer = null;
    _isLoading = true;
    _attempt += 1;

    _bannerAd?.dispose();
    _bannerAd = null;
    if (mounted) setState(() => _isAdLoaded = false);

    if (kDebugMode) {
      debugPrint(
        'BannerAd(gameResult) load start: adUnitId=${AdMobIds.gameResultBanner}',
      );
    }
    final int width = MediaQuery.of(context).size.width.toInt();
    final size =
        await AdSize.getCurrentOrientationAnchoredAdaptiveBannerAdSize(width);
    if (size == null || !mounted) {
      _isLoading = false;
      _scheduleRetry();
      if (kDebugMode) {
        debugPrint('BannerAd(gameResult) size is null for width=$width');
      }
      return;
    }

    setState(() => _adSize = size);

    _bannerAd = BannerAd(
      adUnitId: AdMobIds.gameResultBanner,
      size: size,
      request: const AdRequest(),
      listener: BannerAdListener(
        onPaidEvent: (_, valueMicros, __, currencyCode) {
          sl<AnalyticsService>().logAdImpression(
            format: 'banner',
            adUnitId: AdMobIds.gameResultBanner,
            valueMicros: valueMicros,
            currencyCode: currencyCode,
          );
        },
        onAdLoaded: (_) {
          _isLoading = false;
          _attempt = 0;
          if (mounted) setState(() => _isAdLoaded = true);
          if (kDebugMode) {
            debugPrint(
              'BannerAd(gameResult) loaded: size=${size.width}x${size.height}',
            );
          }
        },
        onAdImpression: (_) {
          sl<AnalyticsService>().logAdsShown(
            format: 'banner',
            placement: 'game_result',
          );
        },
        onAdFailedToLoad: (ad, error) {
          ad.dispose();
          _isLoading = false;
          if (mounted) setState(() => _isAdLoaded = false);
          sl<AnalyticsService>().logAdsFailed(
            format: 'banner',
            placement: 'game_result',
            reason: 'load_failed_${error.code}',
          );
          if (kDebugMode) {
            debugPrint(
              'BannerAd(gameResult) failed: code=${error.code} domain=${error.domain} message=${error.message}',
            );
          }
          _scheduleRetry();
        },
      ),
    )..load();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _retryTimer?.cancel();
    _bannerAd?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isPremium = context.watch<IsUserPremiumCubit>().state;
    if (isPremium) return const SizedBox.shrink();

    return BlocListener<InternetConnectionCubit, InternetConnectionState>(
      listener: (context, state) {
        if (state is InternetConnected && !isPremium) {
          if (!_isAdLoaded) {
            if (_attempt >= _maxLoadAttempts) _attempt = 0;
            _loadBanner();
          }
        }
      },
      child: _isAdLoaded && _bannerAd != null && _adSize != null
          ? SizedBox(
              width: MediaQuery.of(context).size.width,
              height: _adSize!.height.toDouble(),
              child: AdWidget(ad: _bannerAd!),
            )
          : const SizedBox.shrink(),
    );
  }
}
