import 'package:ben_kimim/core/analytics/analytics_service.dart';
import 'package:ben_kimim/service_locator.dart';
import 'package:ben_kimim/domain/app_purchase/entity/product_entity.dart';
import 'package:ben_kimim/presentation/premium/bloc/load_products_cubit.dart';
import 'package:ben_kimim/presentation/premium/bloc/load_products_state.dart';
import 'package:ben_kimim/presentation/premium/bloc/premium_status_cubit.dart';
import 'package:ben_kimim/presentation/premium/bloc/premium_status_state.dart';
import 'package:ben_kimim/presentation/premium/bloc/purchase_cubit.dart';
import 'package:ben_kimim/presentation/premium/bloc/purchase_state.dart';
import 'package:ben_kimim/presentation/premium/bloc/selected_plan_cubit.dart';
import 'package:ben_kimim/presentation/premium/page/premium_info.dart';
import 'package:ben_kimim/core/configs/legal_urls.dart';
import 'package:ben_kimim/core/configs/theme/app_color.dart';
import 'package:flutter/material.dart';
import 'dart:io' show Platform;
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:google_mobile_ads/google_mobile_ads.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:url_launcher/url_launcher.dart';

class PremiumPage extends StatelessWidget {
  const PremiumPage({super.key});

  /// Tam ekran paywall; sağ üstte kapat (X) butonu vardır.
  static Future<void> showModal(
    BuildContext context, {
    required String source,
  }) {
    sl<AnalyticsService>().logPremiumViewed(source: source);
    return Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        fullscreenDialog: true,
        builder: (modalContext) => Material(
          color: const Color(0xFFF5F7FA),
          child: Stack(
            children: [
              const PremiumPage(),
              SafeArea(
                child: Align(
                  alignment: Alignment.topRight,
                  child: IconButton(
                    tooltip: 'Kapat',
                    onPressed: () => Navigator.of(modalContext).pop(),
                    icon: Icon(
                      Icons.close_rounded,
                      size: 28.sp,
                      color: Colors.grey.shade700,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  String _normalizeId(String productId) {
    final beforeColon = productId.split(':').first;
    final dotParts = beforeColon.split('.');
    return dotParts.isNotEmpty ? dotParts.last : beforeColon;
  }

  @override
  Widget build(BuildContext context) {
    return MultiBlocProvider(
      providers: [
        BlocProvider(create: (context) => LoadProductsCubit()..loadProducts()),
        BlocProvider(create: (context) => SelectedPlanCubit()),
      ],
      child: BlocBuilder<PremiumStatusCubit, PremiumStatusState>(
        builder: (context, state) {
          if (state is PremiumActive) {
            final productsState = context.read<LoadProductsCubit>().state;

            ProductEntity? product;
            final purchase = state.purchase;

            if (productsState is LoadProductsSuccess &&
                productsState.products.isNotEmpty) {
              product = productsState.products.firstWhere(
                (p) =>
                    _normalizeId(p.productId) ==
                    _normalizeId(state.purchase.productId),
                orElse: () => productsState.products.first,
              );
            } else {
              product = null;
            }

            return PremiumInfoPage(
              purchase: purchase,
              product: product,
            );
          }

          final statusErrorMessage =
              state is PremiumStatusFailure ? state.message : null;

          return Scaffold(
            backgroundColor: const Color(0xFFF5F7FA),
            body: BlocListener<PurchaseCubit, PurchaseState>(
              listenWhen: (previous, current) =>
                  current is PurchaseSuccess || current is PurchaseFailure,
              listener: (context, state) {
                if (state is PurchaseSuccess) {
                  context.read<PremiumStatusCubit>().checkPremiumStatus();
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text(
                        'Üyelik güncellendi.',
                        style: TextStyle(fontSize: 14.sp),
                      ),
                    ),
                  );
                } else if (state is PurchaseFailure) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text(
                        state.message,
                        style: TextStyle(fontSize: 14.sp),
                      ),
                    ),
                  );
                }
              },
              child: SafeArea(
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    return SingleChildScrollView(
                      padding: EdgeInsets.symmetric(
                        horizontal: 20.w,
                        vertical: 12.h,
                      ),
                      child: ConstrainedBox(
                        constraints: BoxConstraints(
                          minHeight: constraints.maxHeight,
                        ),
                        child: IntrinsicHeight(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              const _HeaderSection(),
                              SizedBox(height: 16.h),
                              const _FeaturesSection(),
                              if (statusErrorMessage != null) ...[
                                SizedBox(height: 14.h),
                                Container(
                                  padding: EdgeInsets.symmetric(
                                    horizontal: 14.w,
                                    vertical: 12.h,
                                  ),
                                  decoration: BoxDecoration(
                                    color: Colors.white,
                                    borderRadius: BorderRadius.circular(16.r),
                                    border: Border.all(
                                      color:
                                          Colors.orange.withValues(alpha: 0.25),
                                    ),
                                    boxShadow: [
                                      BoxShadow(
                                        color: Colors.black
                                            .withValues(alpha: 0.04),
                                        blurRadius: 10,
                                        offset: const Offset(0, 3),
                                      ),
                                    ],
                                  ),
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.stretch,
                                    children: [
                                      Row(
                                        children: [
                                          Icon(
                                            Icons.info_outline,
                                            color: Colors.orange.shade800,
                                            size: 22.sp,
                                          ),
                                          SizedBox(width: 8.w),
                                          Expanded(
                                            child: Text(
                                              'Üyelik doğrulanamadı',
                                              style: TextStyle(
                                                fontSize: 15.sp,
                                                fontWeight: FontWeight.w800,
                                                color: Colors.black87,
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                      SizedBox(height: 8.h),
                                      Text(
                                        statusErrorMessage,
                                        style: TextStyle(
                                          fontSize: 13.sp,
                                          height: 1.35,
                                          color: Colors.grey.shade800,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                      SizedBox(height: 10.h),
                                      OutlinedButton(
                                        onPressed: () => context
                                            .read<PremiumStatusCubit>()
                                            .checkPremiumStatus(),
                                        style: OutlinedButton.styleFrom(
                                          side: BorderSide(
                                            color: AppColors.primary
                                                .withValues(alpha: 0.35),
                                          ),
                                          shape: RoundedRectangleBorder(
                                            borderRadius:
                                                BorderRadius.circular(12.r),
                                          ),
                                          padding: EdgeInsets.symmetric(
                                              vertical: 10.h),
                                        ),
                                        child: Text(
                                          'Tekrar dene',
                                          style: TextStyle(
                                            fontSize: 14.sp,
                                            fontWeight: FontWeight.w800,
                                            color: AppColors.primary,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                              SizedBox(height: 20.h),
                              Text(
                                'Plan seçin',
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  fontSize: 16.sp,
                                  fontWeight: FontWeight.w700,
                                  color: AppColors.primary,
                                ),
                              ),
                              SizedBox(height: 10.h),
                              const _PlansSection(),
                              SizedBox(height: 18.h),
                              const _LegalLinksCard(),
                              SizedBox(height: 14.h),
                              const _PaymentInfoText(),
                              SizedBox(height: 12.h),
                              const _StartButton(),
                              SizedBox(height: 8.h),
                              const _RestorePurchasesButton(),
                              SizedBox(height: 16.h),
                            ],
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

/* ---------------- HEADER ---------------- */

class _HeaderSection extends StatelessWidget {
  const _HeaderSection();

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Icon(
          Icons.workspace_premium,
          color: AppColors.primary,
          size: 72.sp,
        ),
        SizedBox(height: 8.h),
        Text(
          'Tahmin Et VIP',
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 22.sp,
            fontWeight: FontWeight.w800,
            color: AppColors.primary,
            letterSpacing: 0.3,
          ),
        ),
        SizedBox(height: 6.h),
        Padding(
          padding: EdgeInsets.symmetric(horizontal: 12.w),
          child: Text(
            'Tahmin Et VIP: tüm destelere erişim ve reklamsız kullanım. Abonelik veya tek seferlik ödeme seçebilirsiniz.',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 14.sp,
              height: 1.35,
              color: Colors.grey.shade800,
            ),
          ),
        ),
      ],
    );
  }
}

/* ---------------- FEATURES ---------------- */

class _FeaturesSection extends StatelessWidget {
  const _FeaturesSection();

  @override
  Widget build(BuildContext context) {
    return Column(
      children: const [
        _FeatureRow(icon: Icons.style, text: "Tüm desteleri oyna"),
        SizedBox(height: 6),
        _FeatureRow(icon: Icons.block, text: "Tüm reklamları kaldır"),
      ],
    );
  }
}

class _FeatureRow extends StatelessWidget {
  final IconData icon;
  final String text;

  const _FeatureRow({required this.icon, required this.text});

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Icon(icon, size: 24.sp),
        SizedBox(width: 8.w),
        Text(text, style: TextStyle(fontSize: 18.sp)),
        SizedBox(width: 10.w),
        Icon(Icons.check_circle, color: Colors.green, size: 24.sp),
      ],
    );
  }
}

/* ---------------- PLANS ---------------- */

class _PlansSection extends StatelessWidget {
  const _PlansSection();

  String _normalizeId(String productId) {
    final beforeColon = productId.split(':').first;
    final dotParts = beforeColon.split('.');
    return dotParts.isNotEmpty ? dotParts.last : beforeColon;
  }

  ProductEntity? _findProduct(
    List<ProductEntity> products,
    String baseProductId,
  ) {
    for (final p in products) {
      if (_normalizeId(p.productId) == baseProductId) return p;
    }
    return null;
  }

  String _getTitle(String productId) {
    switch (_normalizeId(productId)) {
      case 'weekly_premium':
        return 'Haftalık Üyelik';
      case 'monthly_premium':
        return 'Aylık Üyelik';
      case 'yearly_premium':
        return 'Yıllık Üyelik';
      case 'lifetime_vip':
        return 'Ömür Boyu VIP';
      default:
        return '';
    }
  }

  /// App Store 3.1.2(c): abonelik başlığı mümkünse mağazadaki IAP adıyla aynı olmalı.
  String _subscriptionDisplayTitle(ProductEntity p) {
    if (_normalizeId(p.productId) == 'lifetime_vip') {
      return _getTitle(p.productId);
    }
    final fromStore = p.title.trim();
    if (fromStore.isNotEmpty) return fromStore;
    return _getTitle(p.productId);
  }

  /// Apple 3.1.2: abonelik süresi açıkça (hafta/ay/yıl).
  String _periodLine(String productId) {
    switch (_normalizeId(productId)) {
      case 'weekly_premium':
        return 'Süre: 1 hafta · otomatik yenilenir';
      case 'monthly_premium':
        return 'Süre: 1 ay · otomatik yenilenir';
      case 'yearly_premium':
        return 'Süre: 1 yıl · otomatik yenilenir';
      case 'lifetime_vip':
        return 'Tek seferlik ödeme · süresiz erişim';
      default:
        return '';
    }
  }

  String? _yearlyPerMonthLine(ProductEntity yearly) {
    if (yearly.rawPrice <= 0) return null;
    final perMonth = yearly.rawPrice / 12.0;
    final s = _formatMoneyLikePriceString(yearly.price, perMonth);
    return 'Yaklaşık $s / ay';
  }

  String _formatMoneyLikePriceString(String templatePrice, double value) {
    final t = templatePrice.trim();
    if (t.contains('₺')) {
      final p = value.toStringAsFixed(2).split('.');
      return '₺${p[0]},${p[1]}';
    }
    final upper = t.toUpperCase();
    if (upper.contains('TRY')) {
      return 'TRY ${value.toStringAsFixed(2)}';
    }
    if (t.startsWith(r'$')) {
      return r'$' + value.toStringAsFixed(2);
    }
    if (t.contains('€')) {
      return '${value.toStringAsFixed(2).replaceAll('.', ',')} €';
    }
    return value.toStringAsFixed(2);
  }

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<LoadProductsCubit, LoadProductsState>(
      builder: (context, state) {
        if (state is LoadProductsLoading) {
          return const Center(child: CircularProgressIndicator());
        }
        if (state is LoadProductsFailure) {
          return Container(
            padding: EdgeInsets.symmetric(horizontal: 14.w, vertical: 14.h),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16.r),
              border: Border.all(color: Colors.red.withValues(alpha: 0.22)),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.04),
                  blurRadius: 10,
                  offset: const Offset(0, 3),
                ),
              ],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Icon(Icons.info_outline, color: Colors.red, size: 22.sp),
                    SizedBox(width: 8.w),
                    Expanded(
                      child: Text(
                        'Üyelik seçenekleri yüklenemedi',
                        style: TextStyle(
                          fontSize: 15.sp,
                          fontWeight: FontWeight.w800,
                          color: Colors.black87,
                        ),
                      ),
                    ),
                  ],
                ),
                SizedBox(height: 8.h),
                Text(
                  state.message,
                  style: TextStyle(
                    fontSize: 13.sp,
                    height: 1.35,
                    color: Colors.grey.shade800,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                SizedBox(height: 12.h),
                ElevatedButton(
                  onPressed: () =>
                      context.read<LoadProductsCubit>().loadProducts(),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.primary,
                    padding: EdgeInsets.symmetric(vertical: 12.h),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12.r),
                    ),
                  ),
                  child: Text(
                    'Tekrar dene',
                    style: TextStyle(
                      fontSize: 15.sp,
                      fontWeight: FontWeight.w800,
                      color: Colors.white,
                    ),
                  ),
                ),
              ],
            ),
          );
        }
        if (state is LoadProductsSuccess) {
          final products = state.products;
          final selectedProductId = context.watch<SelectedPlanCubit>().state;
          final isPurchasing =
              context.watch<PurchaseCubit>().state is PurchaseInProgress;

          final weekly = _findProduct(products, 'weekly_premium');
          final yearly = _findProduct(products, 'yearly_premium');
          // Ömür boyu isteğe bağlı: yoksa yalnızca yıllık + haftalık görünür.
          final lifetime = _findProduct(products, 'lifetime_vip');
          // Aylık plan kodda duruyor ama paywall'da gösterilmiyor.

          // Sıra: ömür boyu, yıllık, haftalık. Varsayılan seçim listedeki ilk plan.
          final plans = <ProductEntity>[
            if (lifetime != null) lifetime,
            if (yearly != null) yearly,
            if (weekly != null) weekly,
          ];
          if (plans.isEmpty) return const SizedBox.shrink();

          if (selectedProductId == null) {
            WidgetsBinding.instance.addPostFrameCallback((_) {
              if (context.read<SelectedPlanCubit>().state == null) {
                context.read<SelectedPlanCubit>().selectPlan(
                      plans.first.productId,
                    );
              }
            });
          }

          return Column(
            children: [
              for (final plan in plans)
                PlanTile(
                  title: _subscriptionDisplayTitle(plan),
                  periodLine: _periodLine(plan.productId),
                  unitPriceLine:
                      plan == yearly ? _yearlyPerMonthLine(plan) : null,
                  price: plan.price,
                  selected: selectedProductId == plan.productId,
                  onTap: () {
                    if (!isPurchasing) {
                      context
                          .read<SelectedPlanCubit>()
                          .selectPlan(plan.productId);
                    }
                  },
                ),
            ],
          );
        }
        return const SizedBox.shrink();
      },
    );
  }
}

/* ---------------- PLAN TILE ---------------- */

class PlanTile extends StatelessWidget {
  final String title;
  final String periodLine;
  final String? unitPriceLine;
  final String price;
  final bool selected;
  final VoidCallback onTap;

  const PlanTile({
    super.key,
    required this.title,
    required this.periodLine,
    this.unitPriceLine,
    required this.price,
    required this.onTap,
    this.selected = false,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Container(
            margin: EdgeInsets.only(bottom: 10.h),
            padding: EdgeInsets.fromLTRB(14.w, 14.h, 14.w, 14.h),
            decoration: BoxDecoration(
              color: selected
                  ? AppColors.primary.withValues(alpha: 0.08)
                  : Colors.white,
              borderRadius: BorderRadius.circular(16.r),
              border: Border.all(
                color: selected ? AppColors.primary : Colors.grey.shade300,
                width: selected ? 2.w : 1,
              ),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.04),
                  blurRadius: 8,
                  offset: const Offset(0, 2),
                ),
              ],
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: TextStyle(
                          fontSize: 17.sp,
                          fontWeight:
                              selected ? FontWeight.w800 : FontWeight.w600,
                          color: Colors.black87,
                        ),
                      ),
                      SizedBox(height: 4.h),
                      Text(
                        periodLine,
                        style: TextStyle(
                          fontSize: 12.sp,
                          height: 1.25,
                          color: Colors.grey.shade700,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ],
                  ),
                ),
                SizedBox(width: 8.w),
                Expanded(
                  child: Padding(
                    padding: EdgeInsets.zero,
                    child: Align(
                      alignment: Alignment.centerRight,
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Text(
                            price,
                            textAlign: TextAlign.end,
                            style: TextStyle(
                              fontSize: 17.sp,
                              color: AppColors.primary,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          if (unitPriceLine != null &&
                              unitPriceLine!.isNotEmpty) ...[
                            SizedBox(height: 4.h),
                            Text(
                              unitPriceLine!,
                              textAlign: TextAlign.end,
                              style: TextStyle(
                                fontSize: 11.sp,
                                color: Colors.grey.shade600,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/* ---------------- LEGAL (satın alma öncesi) ---------------- */

class _LegalLinksCard extends StatelessWidget {
  const _LegalLinksCard();

  @override
  Widget build(BuildContext context) {
    final termsUrl =
        Platform.isIOS ? LegalUrls.appleStandardEula : LegalUrls.termsOfUse;
    return Container(
      padding: EdgeInsets.symmetric(horizontal: 14.w, vertical: 14.h),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16.r),
        border: Border.all(color: AppColors.primary.withValues(alpha: 0.25)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.05),
            blurRadius: 10,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Icon(Icons.gavel_outlined, size: 20.sp, color: AppColors.primary),
              SizedBox(width: 8.w),
              Expanded(
                child: Text(
                  'Gizlilik Politikası ve Kullanım Şartları (EULA)',
                  style: TextStyle(
                    fontSize: 15.sp,
                    fontWeight: FontWeight.w800,
                    color: Colors.black87,
                  ),
                ),
              ),
            ],
          ),
          SizedBox(height: 6.h),
          Text(
            'Satın almadan önce belgeleri açabilirsiniz. Kullanım Şartları (EULA); lisans, abonelik ve mağaza koşullarını içerir.',
            style: TextStyle(
              fontSize: 12.sp,
              height: 1.35,
              color: Colors.grey.shade700,
            ),
          ),
          SizedBox(height: 12.h),
          Row(
            children: [
              Expanded(
                child: _LegalLinkButton(
                  label: 'Gizlilik Politikası',
                  url: LegalUrls.privacyPolicy,
                ),
              ),
              SizedBox(width: 10.w),
              Expanded(
                child: _LegalLinkButton(
                  label: 'Kullanım Şartları (EULA)',
                  url: termsUrl,
                ),
              ),
            ],
          ),
          const _PrivacyOptionsButton(),
        ],
      ),
    );
  }
}

/// UMP: rıza tercihlerini yeniden açar. Yalnızca GDPR gibi bölgelerde görünür.
class _PrivacyOptionsButton extends StatefulWidget {
  const _PrivacyOptionsButton();

  @override
  State<_PrivacyOptionsButton> createState() => _PrivacyOptionsButtonState();
}

class _PrivacyOptionsButtonState extends State<_PrivacyOptionsButton> {
  bool _required = false;

  @override
  void initState() {
    super.initState();
    _check();
  }

  Future<void> _check() async {
    if (kIsWeb) return;
    try {
      final status = await ConsentInformation.instance
          .getPrivacyOptionsRequirementStatus();
      if (!mounted) return;
      setState(() {
        _required = status == PrivacyOptionsRequirementStatus.required;
      });
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    if (!_required) return const SizedBox.shrink();
    return Padding(
      padding: EdgeInsets.only(top: 10.h),
      child: Material(
        color: AppColors.primary.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(12.r),
        child: InkWell(
          onTap: () => ConsentForm.showPrivacyOptionsForm((_) {}),
          borderRadius: BorderRadius.circular(12.r),
          child: Padding(
            padding: EdgeInsets.symmetric(vertical: 12.h, horizontal: 8.w),
            child: Text(
              'Reklam Gizliliği Tercihleri',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 13.sp,
                fontWeight: FontWeight.w700,
                color: AppColors.primary,
                decoration: TextDecoration.underline,
                decorationColor: AppColors.primary,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _LegalLinkButton extends StatelessWidget {
  final String label;
  final String url;

  const _LegalLinkButton({required this.label, required this.url});

  Future<void> _open() async {
    final uri = Uri.parse(url);
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.primary.withValues(alpha: 0.1),
      borderRadius: BorderRadius.circular(12.r),
      child: InkWell(
        onTap: _open,
        borderRadius: BorderRadius.circular(12.r),
        child: Padding(
          padding: EdgeInsets.symmetric(vertical: 12.h, horizontal: 8.w),
          child: Text(
            label,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 13.sp,
              fontWeight: FontWeight.w700,
              color: AppColors.primary,
              decoration: TextDecoration.underline,
              decorationColor: AppColors.primary,
            ),
          ),
        ),
      ),
    );
  }
}

/* ---------------- PAYMENT INFO ---------------- */

class _PaymentInfoText extends StatelessWidget {
  const _PaymentInfoText();

  @override
  Widget build(BuildContext context) {
    final selected = context.watch<SelectedPlanCubit>().state;
    final isLifetime = selected != null &&
        selected.split(':').first.split('.').last == 'lifetime_vip';
    final text = isLifetime
        ? "Tek seferlik ödeme. Abonelik değildir, yenilenmez. Fiyat App Store veya Google Play’de görünen güncel tutardır; ödeme satın alma onayından sonra hesabınızdan tahsil edilir."
        : "Fiyatlar App Store veya Google Play’de görünen güncel tutardır. Satın alma onayından sonra ödeme hesabınızdan tahsil edilir. Abonelik, seçtiğiniz dönem sonunda otomatik yenilenir; iptal ve yönetim için mağaza hesabınızı kullanın.";
    return Text(
      text,
      textAlign: TextAlign.center,
      style:
          TextStyle(fontSize: 13.sp, height: 1.4, color: Colors.grey.shade800),
    );
  }
}

/// Apple 3.1.1: Geri yükleme yalnızca kullanıcı bu düğmeye bastığında.
class _RestorePurchasesButton extends StatelessWidget {
  const _RestorePurchasesButton();

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<PurchaseCubit, PurchaseState>(
      builder: (context, state) {
        final loading = state is PurchaseInProgress;
        return Center(
          child: TextButton(
            onPressed:
                loading ? null : () => context.read<PurchaseCubit>().restore(),
            child: Text(
              'Satın Alımları Geri Yükle',
              style: TextStyle(
                fontSize: 15.sp,
                fontWeight: FontWeight.w600,
                color: AppColors.primary,
                decoration: TextDecoration.underline,
              ),
            ),
          ),
        );
      },
    );
  }
}

/* ---------------- BUTTON ---------------- */

class _StartButton extends StatefulWidget {
  const _StartButton();

  @override
  State<_StartButton> createState() => _StartButtonState();
}

class _StartButtonState extends State<_StartButton>
    with SingleTickerProviderStateMixin {
  late AnimationController _pulse;

  @override
  void initState() {
    super.initState();
    _pulse = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 1),
      lowerBound: 0.95,
      upperBound: 1.05,
    )..repeat(reverse: true);
  }

  @override
  void dispose() {
    _pulse.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<LoadProductsCubit, LoadProductsState>(
      builder: (context, productsState) {
        final productsReady = productsState is LoadProductsSuccess &&
            productsState.products.isNotEmpty;

        return BlocBuilder<PurchaseCubit, PurchaseState>(
          builder: (context, purchaseState) {
            final isLoading = purchaseState is PurchaseInProgress;
            final selectedProductId = context.watch<SelectedPlanCubit>().state;
            final canStart =
                productsReady && selectedProductId != null && !isLoading;

            return AnimatedBuilder(
              animation: _pulse,
              builder: (context, child) {
                return Transform.scale(
                  scale: isLoading ? 1 : _pulse.value,
                  child: SizedBox(
                    width: MediaQuery.of(context).size.width * 0.60,
                    child: ElevatedButton(
                      onPressed: canStart
                          ? () {
                              final products = productsState.products;
                              final matches = products.where(
                                (p) => p.productId == selectedProductId,
                              );
                              context.read<PurchaseCubit>().purchaseProduct(
                                    selectedProductId,
                                    product:
                                        matches.isEmpty ? null : matches.first,
                                  );
                            }
                          : () {
                              if (isLoading) return;
                              final msg = productsState is LoadProductsFailure
                                  ? productsState.message
                                  : 'Üyelik seçenekleri yükleniyor. Lütfen biraz bekleyin.';
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  content: Text(
                                    msg,
                                    style: TextStyle(fontSize: 14.sp),
                                  ),
                                ),
                              );
                            },
                      style: ElevatedButton.styleFrom(
                        backgroundColor: canStart
                            ? AppColors.secondary
                            : AppColors.secondary.withValues(alpha: 0.55),
                        padding: EdgeInsets.symmetric(vertical: 16.h),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12.r),
                        ),
                      ),
                      child: isLoading
                          ? SizedBox(
                              height: 24.sp,
                              width: 24.sp,
                              child: const CircularProgressIndicator(
                                color: Colors.white,
                                strokeWidth: 3,
                              ),
                            )
                          : Text(
                              "Şimdi Başla",
                              style: TextStyle(
                                fontSize: 20.sp,
                                fontWeight: FontWeight.bold,
                                color: Colors.white,
                              ),
                            ),
                    ),
                  ),
                );
              },
            );
          },
        );
      },
    );
  }
}
