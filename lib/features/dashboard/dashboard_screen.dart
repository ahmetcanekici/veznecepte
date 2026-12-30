import 'dart:math';

import 'package:fl_chart/fl_chart.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/providers/app_settings_provider.dart';
import '../../core/subscription/subscription_service.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/formatters.dart';
import '../../core/widgets/common_widgets.dart';
import '../../data/models/report_models.dart';
import '../checks/checks_screen.dart';
import '../contacts/contact_detail_screen.dart';
import '../finance/cash_bank_screen.dart';
import '../inventory/inventory_screen.dart';
import '../invoices/invoices_screen.dart';
import '../pos/pos_screen.dart';
import '../sms/sms_automation_screen.dart';
import '../subscription/paywall_screen.dart';

class DashboardScreen extends ConsumerStatefulWidget {
  final ValueChanged<int>? onSelectShellTab;

  const DashboardScreen({super.key, this.onSelectShellTab});

  @override
  ConsumerState<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends ConsumerState<DashboardScreen> {
  DashboardPeriod _period = DashboardPeriod.monthly;

  @override
  Widget build(BuildContext context) {
    final settings = ref.watch(appSettingsProvider);
    final lang = settings.language;
    final s = ref.watch(stringsProvider);
    final summaryAsync = ref.watch(dashboardSummaryProvider(_period));
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final isWide = MediaQuery.sizeOf(context).width >= 700;

    final planLabel = switch (settings.subscriptionTier) {
      SubscriptionTier.starter => 'STARTER',
      SubscriptionTier.pro => 'PRO',
      SubscriptionTier.business => 'BUSINESS',
    };

    return Scaffold(
      appBar: AppBar(
        title: Row(
          children: [
            const BrandLogoBox(size: 30, borderRadius: 8),
            const SizedBox(width: 8),
            Flexible(
              child: Text(
                s.appName,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            const SizedBox(width: 6),
            GestureDetector(
              onTap: () => PaywallGate.openPaywall(context),
              child: StatusPill(
                label: planLabel,
                color: settings.subscriptionTier.isAtLeastPro
                    ? AppColors.emerald
                    : AppColors.amber,
                icon: Icons.workspace_premium_rounded,
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () {
              HapticFeedback.selectionClick();
              ref.read(appSettingsProvider.notifier).toggleLanguage();
            },
            child: Text(
              lang.languageCode.toUpperCase(),
              style: const TextStyle(fontWeight: FontWeight.w800),
            ),
          ),
          IconButton(
            tooltip: s.themeTitle,
            onPressed: () {
              HapticFeedback.selectionClick();
              final next =
                  isDark ? ThemeMode.light : ThemeMode.dark;
              ref.read(appSettingsProvider.notifier).setThemeMode(next);
            },
            icon: Icon(
              isDark ? Icons.light_mode_rounded : Icons.dark_mode_rounded,
              size: 20,
            ),
          ),
        ],
      ),
      body: summaryAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text('Hata: $e')),
        data: (summary) => RefreshIndicator(
          onRefresh: () async {
            ref.invalidate(dashboardSummaryProvider(_period));
          },
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
            children: [
              // Period Segmented Selector
              SegmentedButton<DashboardPeriod>(
                segments: [
                  ButtonSegment(
                    value: DashboardPeriod.daily,
                    label: Text(s.daily),
                  ),
                  ButtonSegment(
                    value: DashboardPeriod.weekly,
                    label: Text(s.weekly),
                  ),
                  ButtonSegment(
                    value: DashboardPeriod.monthly,
                    label: Text(s.monthly),
                  ),
                ],
                selected: {_period},
                onSelectionChanged: (sel) {
                  HapticFeedback.selectionClick();
                  setState(() => _period = sel.first);
                },
              ),
              const SizedBox(height: 14),

              // Cash + Bank Total Liquidity Hero Card
              Card(
                clipBehavior: Clip.antiAlias,
                child: InkWell(
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => const CashBankScreen(),
                    ),
                  ),
                  child: Container(
                    padding: const EdgeInsets.all(16),
                    decoration: const BoxDecoration(
                      gradient: LinearGradient(
                        colors: [AppColors.primary, Color(0xFF3730A3)],
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                      ),
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                s.trEn(
                                  'Kasa & Banka Toplam Nakit Varlığı',
                                  'Total Cash & Bank Liquidity',
                                ),
                                style: const TextStyle(
                                  color: Colors.white70,
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              const SizedBox(height: 6),
                              Text(
                                AppFormatters.currency(
                                  summary.totalCashAndBank,
                                  lang,
                                ),
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 24,
                                  fontWeight: FontWeight.w900,
                                  letterSpacing: -0.5,
                                ),
                              ),
                            ],
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.16),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: const Icon(
                            Icons.account_balance_rounded,
                            color: Colors.white,
                            size: 26,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 12),

              // 4 KPI Cards Grid (2 cols on iPhone, 4 cols on iPad!)
              GridView.count(
                crossAxisCount: isWide ? 4 : 2,
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                crossAxisSpacing: 10,
                mainAxisSpacing: 10,
                childAspectRatio: isWide ? 1.85 : 1.52,
                children: [
                  FintechKpiCard(
                    title: s.revenue,
                    value: AppFormatters.currency(summary.revenue, lang),
                    subtitle: '${summary.salesCount} ${s.trEn("Fatura", "Invoices")}',
                    icon: Icons.trending_up_rounded,
                    accentColor: AppColors.primary,
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => const InvoicesScreen(),
                      ),
                    ),
                  ),
                  FintechKpiCard(
                    title: s.netProfit,
                    value: AppFormatters.currency(summary.netProfit, lang),
                    subtitle: s.trEn('Net Faaliyet Kârı', 'Net Operating Profit'),
                    icon: Icons.pie_chart_outline_rounded,
                    accentColor: summary.netProfit >= 0
                        ? AppColors.emerald
                        : AppColors.rose,
                  ),
                  FintechKpiCard(
                    title: s.receivables,
                    value: AppFormatters.currency(
                      summary.totalReceivables,
                      lang,
                    ),
                    subtitle:
                        '${summary.overdueContacts.length} ${s.trEn("Vadesi Geçmiş", "Overdue")}',
                    icon: Icons.call_received_rounded,
                    accentColor: AppColors.amber,
                    onTap: () => widget.onSelectShellTab?.call(3),
                  ),
                  FintechKpiCard(
                    title: s.payables,
                    value: AppFormatters.currency(summary.totalPayables, lang),
                    subtitle: s.trEn('Tedarikçi Borçları', 'Supplier Payables'),
                    icon: Icons.call_made_rounded,
                    accentColor: AppColors.rose,
                    onTap: () => widget.onSelectShellTab?.call(3),
                  ),
                ],
              ),
              const SizedBox(height: 16),

              // Quick Operations Row
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    _QuickActionChip(
                      icon: Icons.qr_code_scanner_rounded,
                      label: s.trEn('Hızlı Satış', 'POS Sale'),
                      color: AppColors.emerald,
                      onTap: () => widget.onSelectShellTab?.call(2),
                    ),
                    const SizedBox(width: 8),
                    _QuickActionChip(
                      icon: Icons.local_shipping_outlined,
                      label: s.trEn('Mal Alımı', 'Stock Purchase'),
                      color: AppColors.secondary,
                      onTap: () => Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) =>
                              const PosScreen(initialPurchaseMode: true),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    _QuickActionChip(
                      icon: Icons.receipt_long_outlined,
                      label: s.modInvoices,
                      color: AppColors.primary,
                      onTap: () => Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) => const InvoicesScreen(),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    _QuickActionChip(
                      icon: Icons.request_quote_outlined,
                      label: s.modChecks,
                      color: AppColors.violet,
                      onTap: () async {
                        final ok = await PaywallGate.ensureProFeature(
                          context,
                          ref,
                          featureNameTr: 'Çek & Senet Modülü',
                          featureNameEn: 'Checks & Promissory Notes',
                        );
                        if (!ok || !context.mounted) return;
                        await Navigator.of(context).push(
                          MaterialPageRoute<void>(
                            builder: (_) => const ChecksScreen(),
                          ),
                        );
                      },
                    ),
                    const SizedBox(width: 8),
                    _QuickActionChip(
                      icon: Icons.sms_outlined,
                      label: s.modSms,
                      color: AppColors.amber,
                      onTap: () async {
                        final ok = await PaywallGate.ensureProFeature(
                          context,
                          ref,
                          featureNameTr: 'SMS & Alacak Otomasyonu',
                          featureNameEn: 'SMS & Overdue Automation',
                        );
                        if (!ok || !context.mounted) return;
                        await Navigator.of(context).push(
                          MaterialPageRoute<void>(
                            builder: (_) => const SmsAutomationScreen(),
                          ),
                        );
                      },
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),

              // fl_chart Revenue & Profit Trend Card
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            s.trendChartTitle,
                            style: const TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          Row(
                            children: [
                              _LegendDot(
                                color: AppColors.primary,
                                label: s.trEn('Ciro', 'Revenue'),
                              ),
                              const SizedBox(width: 10),
                              _LegendDot(
                                color: AppColors.emerald,
                                label: s.trEn('Net Kâr', 'Profit'),
                              ),
                            ],
                          ),
                        ],
                      ),
                      const SizedBox(height: 18),
                      SizedBox(
                        height: 195,
                        child: _RevenueProfitTrendChart(
                          points: summary.trendPoints,
                          isDark: isDark,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 16),

              // Overdue Receivables Alert Card
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(15),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          const Icon(
                            Icons.schedule_send_rounded,
                            color: AppColors.rose,
                            size: 20,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              '${s.overdueReceivablesAlerts} (${summary.overdueContacts.length})',
                              style: const TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                          TextButton(
                            onPressed: () async {
                              final ok = await PaywallGate.ensureProFeature(
                                context,
                                ref,
                                featureNameTr: 'SMS Alacak Hatırlatma',
                                featureNameEn: 'SMS Overdue Reminders',
                              );
                              if (!ok || !context.mounted) return;
                              await Navigator.of(context).push(
                                MaterialPageRoute<void>(
                                  builder: (_) => const SmsAutomationScreen(),
                                ),
                              );
                            },
                            child: Text(s.trEn('Toplu SMS', 'Send SMS')),
                          ),
                        ],
                      ),
                      if (summary.overdueContacts.isEmpty)
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 8),
                          child: Text(
                            s.trEn(
                              'Vadesi geçmiş alacak bulunmuyor.',
                              'No overdue receivables.',
                            ),
                            style: const TextStyle(fontSize: 13),
                          ),
                        )
                      else
                        for (final c in summary.overdueContacts)
                          ListTile(
                            contentPadding: EdgeInsets.zero,
                            dense: true,
                            onTap: () => Navigator.of(context).push(
                              MaterialPageRoute<void>(
                                builder: (_) =>
                                    ContactDetailScreen(contactId: c.id!),
                              ),
                            ),
                            title: Text(
                              c.name,
                              style: const TextStyle(
                                fontWeight: FontWeight.w700,
                                fontSize: 13.5,
                              ),
                            ),
                            subtitle: Text(
                              s.trEn(
                                '${c.overdueDays()} gün gecikmiş',
                                '${c.overdueDays()} days overdue',
                              ),
                              style: const TextStyle(
                                color: AppColors.rose,
                                fontWeight: FontWeight.w600,
                                fontSize: 12,
                              ),
                            ),
                            trailing: Text(
                              AppFormatters.currency(c.balance, lang),
                              style: const TextStyle(
                                fontWeight: FontWeight.w800,
                                fontSize: 14,
                                color: AppColors.rose,
                              ),
                            ),
                          ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 14),

              // Critical Stock Alert Card
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(15),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          const Icon(
                            Icons.warning_amber_rounded,
                            color: AppColors.amber,
                            size: 20,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              '${s.criticalStockAlerts} (${summary.criticalProducts.length})',
                              style: const TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                          TextButton(
                            onPressed: () => Navigator.of(context).push(
                              MaterialPageRoute<void>(
                                builder: (_) => const InventoryScreen(
                                  initialCriticalOnly: true,
                                ),
                              ),
                            ),
                            child: Text(s.trEn('Tümünü Gör', 'View All')),
                          ),
                        ],
                      ),
                      if (summary.criticalProducts.isEmpty)
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 8),
                          child: Text(
                            s.trEn(
                              'Kritik stok altında ürün yok.',
                              'All stock levels are healthy.',
                            ),
                            style: const TextStyle(fontSize: 13),
                          ),
                        )
                      else
                        for (final p in summary.criticalProducts)
                          ListTile(
                            contentPadding: EdgeInsets.zero,
                            dense: true,
                            title: Text(
                              p.name,
                              style: const TextStyle(
                                fontWeight: FontWeight.w700,
                                fontSize: 13.5,
                              ),
                            ),
                            subtitle: Text(
                              '${s.trEn("Eşik", "Min")}: ${AppFormatters.quantity(p.criticalStock, p.unit)} • EAN: ${p.barcode}',
                              style: const TextStyle(fontSize: 11.5),
                            ),
                            trailing: StatusPill(
                              label: AppFormatters.quantity(
                                p.stockQuantity,
                                p.unit,
                              ),
                              color: AppColors.rose,
                            ),
                          ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _QuickActionChip extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback onTap;

  const _QuickActionChip({
    required this.icon,
    required this.label,
    required this.color,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return ActionChip(
      avatar: Icon(icon, size: 17, color: color),
      label: Text(
        label,
        style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 12.5),
      ),
      onPressed: onTap,
    );
  }
}

class _LegendDot extends StatelessWidget {
  final Color color;
  final String label;

  const _LegendDot({required this.color, required this.label});

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 9,
          height: 9,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 4),
        Text(
          label,
          style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600),
        ),
      ],
    );
  }
}

class _RevenueProfitTrendChart extends StatelessWidget {
  final List<DailyTrendPoint> points;
  final bool isDark;

  const _RevenueProfitTrendChart({
    required this.points,
    required this.isDark,
  });

  @override
  Widget build(BuildContext context) {
    if (points.isEmpty) return const SizedBox.shrink();

    double maxY = 1000;
    double minY = 0;
    for (final pt in points) {
      maxY = max(maxY, max(pt.revenue, pt.profit));
      minY = min(minY, pt.profit);
    }
    maxY = maxY * 1.18;
    if (minY < 0) minY = minY * 1.15;

    final revSpots = <FlSpot>[];
    final profSpots = <FlSpot>[];
    for (int i = 0; i < points.length; i++) {
      revSpots.add(FlSpot(i.toDouble(), points[i].revenue));
      profSpots.add(FlSpot(i.toDouble(), points[i].profit));
    }

    return LineChart(
      LineChartData(
        minX: 0,
        maxX: (points.length - 1).toDouble(),
        minY: minY,
        maxY: maxY,
        gridData: FlGridData(
          show: true,
          drawVerticalLine: false,
          getDrawingHorizontalLine: (_) => FlLine(
            color: isDark ? AppColors.darkBorder : AppColors.lightBorder,
            strokeWidth: 1,
          ),
        ),
        borderData: FlBorderData(show: false),
        titlesData: FlTitlesData(
          topTitles: const AxisTitles(
            sideTitles: SideTitles(showTitles: false),
          ),
          rightTitles: const AxisTitles(
            sideTitles: SideTitles(showTitles: false),
          ),
          leftTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              reservedSize: 46,
              getTitlesWidget: (val, _) {
                final k = (val / 1000).toStringAsFixed(0);
                return Text(
                  '₺${k}B',
                  style: TextStyle(
                    fontSize: 10,
                    color: isDark
                        ? AppColors.darkSubtext
                        : AppColors.lightSubtext,
                  ),
                );
              },
            ),
          ),
          bottomTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              interval: 1,
              reservedSize: 26,
              getTitlesWidget: (val, _) {
                final idx = val.round();
                if (idx < 0 || idx >= points.length) {
                  return const SizedBox.shrink();
                }
                return Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Text(
                    points[idx].label,
                    style: TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.w600,
                      color: isDark
                          ? AppColors.darkSubtext
                          : AppColors.lightSubtext,
                    ),
                  ),
                );
              },
            ),
          ),
        ),
        lineBarsData: [
          LineChartBarData(
            spots: revSpots,
            isCurved: true,
            preventCurveOverShooting: true,
            color: AppColors.primary,
            barWidth: 3,
            dotData: const FlDotData(show: true),
            belowBarData: BarAreaData(
              show: true,
              color: AppColors.primary.withValues(alpha: 0.12),
            ),
          ),
          LineChartBarData(
            spots: profSpots,
            isCurved: true,
            preventCurveOverShooting: true,
            color: AppColors.emerald,
            barWidth: 2.6,
            dotData: const FlDotData(show: true),
            belowBarData: BarAreaData(
              show: true,
              color: AppColors.emerald.withValues(alpha: 0.08),
            ),
          ),
        ],
      ),
    );
  }
}
