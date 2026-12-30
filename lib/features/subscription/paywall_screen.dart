import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/providers/app_settings_provider.dart';
import '../../core/subscription/subscription_service.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/formatters.dart';
import '../../core/widgets/common_widgets.dart';
import '../../core/widgets/legal_docs_sheet.dart';
import '../../data/repositories/erp_repository.dart';

class PaywallGate {
  PaywallGate._();

  static Future<bool> ensureProductCapacity(
    BuildContext context,
    WidgetRef ref,
  ) async {
    final tier = ref.read(appSettingsProvider).subscriptionTier;
    final limit = tier.maxProducts;
    if (limit == null) return true;

    final current =
        await ref.read(erpRepositoryProvider).getActiveProductCount();
    if (current < limit) return true;

    if (!context.mounted) return false;
    final s = ref.read(stringsProvider);
    await openPaywall(
      context,
      reasonBanner: s.trEn(
        'Başlangıç paketinde maksimum $limit ürün limitine ulaştınız ($current/$limit). Sınırsız ürün için Pro veya İşletme paketine geçin.',
        'You reached the $limit-product limit on Starter ($current/$limit). Upgrade to Pro or Business for unlimited products.',
      ),
    );
    return ref.read(appSettingsProvider).subscriptionTier.maxProducts == null;
  }

  static Future<bool> ensureContactCapacity(
    BuildContext context,
    WidgetRef ref,
  ) async {
    final tier = ref.read(appSettingsProvider).subscriptionTier;
    final limit = tier.maxContacts;
    if (limit == null) return true;

    final current =
        await ref.read(erpRepositoryProvider).getNonWalkInContactCount();
    if (current < limit) return true;

    if (!context.mounted) return false;
    final s = ref.read(stringsProvider);
    await openPaywall(
      context,
      reasonBanner: s.trEn(
        'Başlangıç paketinde maksimum $limit cari limitine ulaştınız ($current/$limit). Sınırsız cari için Pro pakete yükseltin.',
        'You reached the $limit-contact limit on Starter ($current/$limit). Upgrade to Pro for unlimited contacts.',
      ),
    );
    return ref.read(appSettingsProvider).subscriptionTier.maxContacts == null;
  }

  static Future<bool> ensureProFeature(
    BuildContext context,
    WidgetRef ref, {
    required String featureNameTr,
    required String featureNameEn,
  }) async {
    final tier = ref.read(appSettingsProvider).subscriptionTier;
    if (tier.isAtLeastPro) return true;

    final s = ref.read(stringsProvider);
    await openPaywall(
      context,
      reasonBanner: s.trEn(
        '$featureNameTr özelliği Pro ve İşletme paketlerinde aktiftir.',
        '$featureNameEn requires a Pro or Business subscription.',
      ),
    );
    return ref.read(appSettingsProvider).subscriptionTier.isAtLeastPro;
  }

  static Future<bool> ensureBusinessFeature(
    BuildContext context,
    WidgetRef ref, {
    required String featureNameTr,
    required String featureNameEn,
  }) async {
    final tier = ref.read(appSettingsProvider).subscriptionTier;
    if (tier.isBusiness) return true;

    final s = ref.read(stringsProvider);
    await openPaywall(
      context,
      reasonBanner: s.trEn(
        '$featureNameTr özelliği İşletme (Business) paketinde aktiftir.',
        '$featureNameEn requires the Business plan.',
      ),
    );
    return ref.read(appSettingsProvider).subscriptionTier.isBusiness;
  }

  static Future<void> openPaywall(
    BuildContext context, {
    String? reasonBanner,
  }) async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        fullscreenDialog: true,
        builder: (_) => PaywallScreen(reasonBanner: reasonBanner),
      ),
    );
  }
}

class PaywallScreen extends ConsumerStatefulWidget {
  final String? reasonBanner;

  const PaywallScreen({super.key, this.reasonBanner});

  @override
  ConsumerState<PaywallScreen> createState() => _PaywallScreenState();
}

class _PaywallScreenState extends ConsumerState<PaywallScreen> {
  late BillingCycle _cycle;
  bool _isActivating = false;

  @override
  void initState() {
    super.initState();
    _cycle = ref.read(appSettingsProvider).billingCycle;
  }

  Future<void> _activatePlan(SubscriptionTier tier) async {
    setState(() => _isActivating = true);
    HapticFeedback.mediumImpact();
    await ref.read(appSettingsProvider.notifier).activateSubscription(
          tier: tier,
          cycle: _cycle,
        );
    if (!mounted) return;
    setState(() => _isActivating = false);
    final s = ref.read(stringsProvider);
    AppSnackBar.showSuccess(
      context,
      s.trEn(
        '${_tierTitle(tier, s)} demo olarak başarıyla aktifleştirildi!',
        '${_tierTitle(tier, s)} activated in demo mode!',
      ),
    );
  }

  Future<void> _handleRestorePurchases() async {
    setState(() => _isActivating = true);
    final restored =
        await ref.read(appSettingsProvider.notifier).restorePurchases();
    if (!mounted) return;
    setState(() => _isActivating = false);
    final s = ref.read(stringsProvider);
    if (restored != null) {
      AppSnackBar.showSuccess(
        context,
        s.trEn(
          'Mevcut ${_tierTitle(restored, s)} aboneliğiniz geri yüklendi.',
          'Your ${_tierTitle(restored, s)} subscription has been restored.',
        ),
      );
    } else {
      AppSnackBar.showInfo(
        context,
        s.trEn(
          'Geri yüklenecek aktif bir App Store aboneliği bulunamadı.',
          'No active App Store purchase found to restore.',
        ),
      );
    }
  }

  String _tierTitle(SubscriptionTier tier, dynamic s) {
    return switch (tier) {
      SubscriptionTier.starter => s.starterPlan as String,
      SubscriptionTier.pro => s.proPlan as String,
      SubscriptionTier.business => s.businessPlan as String,
    };
  }

  @override
  Widget build(BuildContext context) {
    final settings = ref.watch(appSettingsProvider);
    final s = ref.watch(stringsProvider);
    final productsAsync = ref.watch(allProductsProvider);
    final contactsAsync = ref.watch(allContactsProvider);
    final isDark = Theme.of(context).brightness == Brightness.dark;

    final productCount = productsAsync.asData?.value.length ?? 0;
    final contactCount = contactsAsync.asData?.value
            .where((c) => !c.isWalkIn)
            .length ??
        0;

    const offerings = StoreKitReadySubscriptionService.catalog;

    return Scaffold(
      appBar: AppBar(
        title: Text(s.modSubscription),
        actions: [
          TextButton(
            onPressed: _isActivating ? null : _handleRestorePurchases,
            child: Text(
              s.trEn('Geri Yükle', 'Restore'),
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          if (widget.reasonBanner != null) ...[
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: AppColors.amber.withValues(alpha: 0.15),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: AppColors.amber.withValues(alpha: 0.45),
                ),
              ),
              child: Row(
                children: [
                  const Icon(
                    Icons.workspace_premium_rounded,
                    color: AppColors.amber,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      widget.reasonBanner!,
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
          ],

          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const BrandLogoBox(size: 44, borderRadius: 12),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          s.paywallTitle,
                          style: const TextStyle(
                            fontSize: 17.5,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(
                    s.trEn(
                      'StoreKit 2 & RevenueCat uyumlu SaaS altyapısı. İnceleme ve test için dilediğiniz paketi tek dokunuşla aktifleştirebilirsiniz.',
                      'StoreKit 2 & RevenueCat ready SaaS architecture. Activate any plan in 1 tap for testing & review.',
                    ),
                    style: TextStyle(
                      fontSize: 12.5,
                      color: isDark
                          ? AppColors.darkSubtext
                          : AppColors.lightSubtext,
                    ),
                  ),
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      Expanded(
                        child: _UsageMeterTile(
                          label: s.trEn('Ürün Limiti', 'Products'),
                          used: productCount,
                          max: settings.subscriptionTier.maxProducts,
                          unlimitedLabel: s.trEn('Sınırsız', 'Unlimited'),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: _UsageMeterTile(
                          label: s.trEn('Cari Limiti', 'Contacts'),
                          used: contactCount,
                          max: settings.subscriptionTier.maxContacts,
                          unlimitedLabel: s.trEn('Sınırsız', 'Unlimited'),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),

          SegmentedButton<BillingCycle>(
            segments: [
              ButtonSegment(
                value: BillingCycle.monthly,
                label: Text(s.billingMonthly),
                icon: const Icon(Icons.calendar_view_month_rounded, size: 16),
              ),
              ButtonSegment(
                value: BillingCycle.yearly,
                label: Text(s.billingYearly),
                icon: const Icon(Icons.local_offer_rounded, size: 16),
              ),
            ],
            selected: {_cycle},
            onSelectionChanged: (sel) {
              HapticFeedback.selectionClick();
              setState(() => _cycle = sel.first);
            },
          ),
          const SizedBox(height: 16),

          for (final off in offerings) ...[
            _PlanCard(
              offering: off,
              cycle: _cycle,
              isCurrent: settings.subscriptionTier == off.tier,
              isBusy: _isActivating,
              title: _tierTitle(off.tier, s),
              popularBadge: off.tier == SubscriptionTier.pro
                  ? s.trEn('EN POPÜLER', 'MOST POPULAR')
                  : null,
              features: _featuresForTier(off.tier, s),
              accentColor: switch (off.tier) {
                SubscriptionTier.starter => AppColors.lightSubtext,
                SubscriptionTier.pro => AppColors.primary,
                SubscriptionTier.business => AppColors.violet,
              },
              onActivate: () => _activatePlan(off.tier),
            ),
            const SizedBox(height: 14),
          ],

          // Apple App Store Guideline 3.1.2 Mandatory Legal & Restore Footer
          const SizedBox(height: 4),
          Text(
            s.trEn(
              'Abonelikler mevcut dönem bitiminden en az 24 saat önce iptal edilmediği sürece otomatik olarak yenilenir. App Store Hesap Ayarları üzerinden istediğiniz zaman iptal edebilirsiniz.',
              'Subscriptions automatically renew unless canceled at least 24 hours prior to the end of the current period. Manage or cancel anytime in App Store Account Settings.',
            ),
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 11.2,
              color: isDark ? AppColors.darkSubtext : AppColors.lightSubtext,
            ),
          ),
          const SizedBox(height: 8),
          Wrap(
            alignment: WrapAlignment.center,
            spacing: 12,
            children: [
              TextButton(
                onPressed: _isActivating ? null : _handleRestorePurchases,
                child: Text(
                  s.trEn('Satın Alımları Geri Yükle', 'Restore Purchases'),
                  style: const TextStyle(fontSize: 12),
                ),
              ),
              TextButton(
                onPressed: () => showLegalDocumentSheet(
                  context,
                  isPrivacyPolicy: true,
                ),
                child: Text(
                  s.trEn('Gizlilik Politikası', 'Privacy Policy'),
                  style: const TextStyle(fontSize: 12),
                ),
              ),
              TextButton(
                onPressed: () => showLegalDocumentSheet(
                  context,
                  isPrivacyPolicy: false,
                ),
                child: Text(
                  s.trEn('Kullanım Koşulları (EULA)', 'Terms of Use (EULA)'),
                  style: const TextStyle(fontSize: 12),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  List<String> _featuresForTier(SubscriptionTier tier, dynamic s) {
    return switch (tier) {
      SubscriptionTier.starter => [
          s.trEn('Maksimum 15 Ürün & 10 Cari', 'Up to 15 Products & 10 Contacts')
              as String,
          s.trEn(
            'Temel Barkodlu Hızlı Satış (POS)',
            'Core Barcode Point of Sale (POS)',
          ) as String,
          s.trEn('Günlük Satış & Stok Özeti', 'Daily Sales & Stock Summary')
              as String,
        ],
      SubscriptionTier.pro => [
          s.trEn('Sınırsız Ürün & Sınırsız Cari', 'Unlimited Products & Contacts')
              as String,
          s.trEn('Çek & Senet Portföy Modülü', 'Checks & Promissory Notes Module')
              as String,
          s.trEn(
            'Profesyonel PDF Fatura & PDF Cari Ekstre',
            'Professional PDF Invoice & Statement',
          ) as String,
          s.trEn(
            'Vadesi Geçmiş Alacak SMS Otomasyonu',
            'Overdue Receivable SMS Automation',
          ) as String,
          s.trEn(
            'Gelişmiş Grafik Raporlar & KDV Analizi',
            'Advanced Chart Analytics & VAT Summary',
          ) as String,
        ],
      SubscriptionTier.business => [
          s.trEn('Tüm Pro Paket Özellikleri Dahil', 'Everything in Pro Included')
              as String,
          s.trEn(
            'Çoklu Kullanıcı / Kasiyer Yetki Yönetimi',
            'Multi-User / Cashier Role Management',
          ) as String,
          s.trEn(
            'Excel Uyumlu CSV & JSON Yedek Dışa Aktarım',
            'Excel-Ready CSV & JSON Backup Export',
          ) as String,
          s.trEn(
            'Sınırsız Kasa, Banka & Depo Hesabı',
            'Unlimited Cash, Bank & Warehouse Accounts',
          ) as String,
        ],
    };
  }
}

class _UsageMeterTile extends StatelessWidget {
  final String label;
  final int used;
  final int? max;
  final String unlimitedLabel;

  const _UsageMeterTile({
    required this.label,
    required this.used,
    required this.max,
    required this.unlimitedLabel,
  });

  @override
  Widget build(BuildContext context) {
    final ratio = max == null ? 0.25 : (used / max!).clamp(0.0, 1.0);
    final isAtLimit = max != null && used >= max!;
    final color = isAtLimit ? AppColors.rose : AppColors.emerald;

    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withValues(alpha: 0.35)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                label,
                style: const TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w600,
                ),
              ),
              Text(
                max == null ? '$used / $unlimitedLabel' : '$used / $max',
                style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w800,
                  color: color,
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: LinearProgressIndicator(
              value: ratio,
              minHeight: 6,
              backgroundColor: color.withValues(alpha: 0.15),
              valueColor: AlwaysStoppedAnimation<Color>(color),
            ),
          ),
        ],
      ),
    );
  }
}

class _PlanCard extends ConsumerWidget {
  final SubscriptionOffering offering;
  final BillingCycle cycle;
  final bool isCurrent;
  final bool isBusy;
  final String title;
  final String? popularBadge;
  final List<String> features;
  final Color accentColor;
  final VoidCallback onActivate;

  const _PlanCard({
    required this.offering,
    required this.cycle,
    required this.isCurrent,
    required this.isBusy,
    required this.title,
    this.popularBadge,
    required this.features,
    required this.accentColor,
    required this.onActivate,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(stringsProvider);
    final lang = ref.watch(appSettingsProvider).language;
    final monthlyPrice = offering.effectiveMonthlyTry(cycle);
    final priceText = monthlyPrice == 0
        ? s.trEn('Ücretsiz', 'Free')
        : '${AppFormatters.currency(monthlyPrice, lang)} / ${s.trEn("ay", "mo")}';

    return Card(
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: BorderSide(
          color: isCurrent
              ? AppColors.emerald
              : (popularBadge != null
                  ? accentColor
                  : Theme.of(context).dividerColor),
          width: isCurrent || popularBadge != null ? 1.8 : 1.0,
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Text(
                    title,
                    style: const TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                if (isCurrent)
                  StatusPill(
                    label: s.activePlanBadge,
                    color: AppColors.emerald,
                    icon: Icons.check_circle_rounded,
                  )
                else if (popularBadge != null)
                  StatusPill(
                    label: popularBadge!,
                    color: accentColor,
                    icon: Icons.auto_awesome_rounded,
                  ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              priceText,
              style: TextStyle(
                fontSize: 22,
                fontWeight: FontWeight.w900,
                color: accentColor,
              ),
            ),
            if (monthlyPrice > 0 && cycle == BillingCycle.yearly)
              Padding(
                padding: const EdgeInsets.only(top: 2),
                child: Text(
                  s.trEn(
                    'Yıllık faturalandırma: ${AppFormatters.currency(offering.yearlyTotalTry(), lang)} (%20 tasarruf)',
                    'Billed annually: ${AppFormatters.currency(offering.yearlyTotalTry(), lang)} (20% off)',
                  ),
                  style: const TextStyle(
                    fontSize: 11.5,
                    color: AppColors.emerald,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            const SizedBox(height: 12),
            for (final f in features)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 3.5),
                child: Row(
                  children: [
                    Icon(
                      Icons.check_circle_outline_rounded,
                      size: 16,
                      color: accentColor,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        f,
                        style: const TextStyle(fontSize: 12.8),
                      ),
                    ),
                  ],
                ),
              ),
            const SizedBox(height: 14),
            SizedBox(
              width: double.infinity,
              child: isCurrent
                  ? OutlinedButton.icon(
                      onPressed: null,
                      icon: const Icon(Icons.verified_rounded, size: 17),
                      label: Text(s.activePlanBadge),
                    )
                  : FilledButton.icon(
                      style: FilledButton.styleFrom(
                        backgroundColor: accentColor,
                      ),
                      onPressed: isBusy ? null : onActivate,
                      icon: const Icon(Icons.bolt_rounded, size: 18),
                      label: Text(s.activateDemoPlan),
                    ),
            ),
          ],
        ),
      ),
    );
  }
}
