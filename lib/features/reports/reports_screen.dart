import 'dart:math';

import 'package:fl_chart/fl_chart.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/providers/app_settings_provider.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/formatters.dart';
import '../../core/widgets/common_widgets.dart';
import '../../data/models/report_models.dart';
import '../../data/repositories/erp_repository.dart';
import '../../data/services/csv_export_service.dart';
import '../subscription/paywall_screen.dart';

enum ReportRangePreset { daily, weekly, monthly, custom }

class ReportsScreen extends ConsumerStatefulWidget {
  const ReportsScreen({super.key});

  @override
  ConsumerState<ReportsScreen> createState() => _ReportsScreenState();
}

class _ReportsScreenState extends ConsumerState<ReportsScreen> {
  ReportRangePreset _preset = ReportRangePreset.monthly;
  late DateTime _startDate;
  late DateTime _endDate;
  bool _exporting = false;

  @override
  void initState() {
    super.initState();
    _applyPreset(ReportRangePreset.monthly);
  }

  void _applyPreset(ReportRangePreset preset) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    setState(() {
      _preset = preset;
      switch (preset) {
        case ReportRangePreset.daily:
          _startDate = today;
          _endDate = now;
        case ReportRangePreset.weekly:
          _startDate = today.subtract(const Duration(days: 6));
          _endDate = now;
        case ReportRangePreset.monthly:
          _startDate = today.subtract(const Duration(days: 29));
          _endDate = now;
        case ReportRangePreset.custom:
          break;
      }
    });
  }

  Future<void> _pickCustomRange() async {
    final picked = await showDateRangePicker(
      context: context,
      firstDate: DateTime.now().subtract(const Duration(days: 730)),
      lastDate: DateTime.now().add(const Duration(days: 1)),
      initialDateRange: DateTimeRange(start: _startDate, end: _endDate),
    );
    if (picked != null) {
      setState(() {
        _preset = ReportRangePreset.custom;
        _startDate = picked.start;
        _endDate = picked.end;
      });
    }
  }

  Future<void> _handleExportCsv(SalesReportSummary report) async {
    final ok = await PaywallGate.ensureBusinessFeature(
      context,
      ref,
      featureNameTr: 'CSV Finansal Rapor Dışa Aktarım',
      featureNameEn: 'CSV Financial Report Export',
    );
    if (!ok || !mounted) return;

    setState(() => _exporting = true);
    final lang = ref.read(appSettingsProvider).language;
    final s = ref.read(stringsProvider);
    final result = await CsvExportService.exportSalesReportCsv(
      report: report,
      lang: lang,
    );
    if (!mounted) return;
    setState(() => _exporting = false);

    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        title: Text(s.trEn('CSV Raporu Hazır', 'CSV Report Exported')),
        content: SizedBox(
          width: 420,
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  '${s.trEn("Dosya", "File")}: ${result.filePath}',
                  style: const TextStyle(
                    fontSize: 11.5,
                    color: AppColors.lightSubtext,
                  ),
                ),
                const SizedBox(height: 10),
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: Theme.of(ctx).scaffoldBackgroundColor,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: SelectableText(
                    result.csvContent,
                    style: const TextStyle(
                      fontFamily: 'monospace',
                      fontSize: 11,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () {
              Clipboard.setData(ClipboardData(text: result.csvContent));
              AppSnackBar.showSuccess(
                context,
                s.trEn('CSV panoya kopyalandı.', 'CSV copied to clipboard.'),
              );
            },
            child: Text(s.trEn('Kopyala', 'Copy')),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: Text(s.close),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    ref.watch(dbRevisionProvider);
    final settings = ref.watch(appSettingsProvider);
    final lang = settings.language;
    final s = ref.watch(stringsProvider);
    final repo = ref.watch(erpRepositoryProvider);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final isWide = MediaQuery.sizeOf(context).width >= 700;

    return FutureBuilder<SalesReportSummary>(
      future: repo.getSalesReport(_startDate, _endDate),
      builder: (context, snap) {
        final report = snap.data;

        return Scaffold(
          appBar: AppBar(
            title: Text(s.modReports),
            actions: [
              if (report != null)
                IconButton(
                  tooltip: s.exportCsv,
                  onPressed:
                      _exporting ? null : () => _handleExportCsv(report),
                  icon: const Icon(Icons.download_rounded),
                ),
            ],
          ),
          body: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              // Date Preset Selector
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  ChoiceChip(
                    label: Text(s.daily),
                    selected: _preset == ReportRangePreset.daily,
                    onSelected: (_) => _applyPreset(ReportRangePreset.daily),
                  ),
                  ChoiceChip(
                    label: Text(s.weekly),
                    selected: _preset == ReportRangePreset.weekly,
                    onSelected: (_) => _applyPreset(ReportRangePreset.weekly),
                  ),
                  ChoiceChip(
                    label: Text(s.monthly),
                    selected: _preset == ReportRangePreset.monthly,
                    onSelected: (_) => _applyPreset(ReportRangePreset.monthly),
                  ),
                  ActionChip(
                    avatar: Icon(
                      Icons.date_range_rounded,
                      size: 16,
                      color: _preset == ReportRangePreset.custom
                          ? AppColors.primary
                          : null,
                    ),
                    label: Text(
                      _preset == ReportRangePreset.custom
                          ? '${AppFormatters.date(_startDate, lang)} - ${AppFormatters.date(_endDate, lang)}'
                          : s.customRange,
                    ),
                    onPressed: _pickCustomRange,
                  ),
                ],
              ),
              const SizedBox(height: 14),

              if (!snap.hasData)
                const Padding(
                  padding: EdgeInsets.all(40),
                  child: Center(child: CircularProgressIndicator()),
                )
              else ...[
                // KPI Summary Grid (2 cols on iPhone, 4 cols on iPad!)
                GridView.count(
                  crossAxisCount: isWide ? 4 : 2,
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  crossAxisSpacing: 10,
                  mainAxisSpacing: 10,
                  childAspectRatio: isWide ? 1.85 : 1.5,
                  children: [
                    FintechKpiCard(
                      title: s.trEn('Toplam Ciro (KDV Dahil)', 'Gross Revenue'),
                      value: AppFormatters.currency(report!.totalRevenue, lang),
                      subtitle:
                          '${s.trEn("Net", "Net")}: ${AppFormatters.currency(report.netSalesExclVat, lang)}',
                      icon: Icons.payments_outlined,
                      accentColor: AppColors.primary,
                    ),
                    FintechKpiCard(
                      title: s.trEn('Satılan Mal Maliyeti', 'Cost of Goods'),
                      value: AppFormatters.currency(
                        report.totalCostOfGoods,
                        lang,
                      ),
                      subtitle:
                          '${report.salesInvoiceCount} ${s.trEn("Satış Faturası", "Sales")}',
                      icon: Icons.inventory_2_outlined,
                      accentColor: AppColors.amber,
                    ),
                    FintechKpiCard(
                      title: s.trEn('Brüt Satış Kârı', 'Gross Profit'),
                      value: AppFormatters.currency(report.grossProfit, lang),
                      subtitle:
                          '${s.trEn("Marj", "Margin")}: ${AppFormatters.percent(report.profitMarginPercent)}',
                      icon: Icons.show_chart_rounded,
                      accentColor: AppColors.emerald,
                    ),
                    FintechKpiCard(
                      title: s.trEn('Net Faaliyet Kârı', 'Net Profit'),
                      value: AppFormatters.currency(report.netProfit, lang),
                      subtitle:
                          '${s.trEn("Gider", "OpEx")}: -${AppFormatters.currency(report.operatingExpenses, lang)}',
                      icon: Icons.account_balance_wallet_outlined,
                      accentColor: report.netProfit >= 0
                          ? AppColors.emeraldDark
                          : AppColors.rose,
                    ),
                  ],
                ),
                const SizedBox(height: 14),

                // Export CSV Action Button
                FilledButton.tonalIcon(
                  onPressed: _exporting ? null : () => _handleExportCsv(report),
                  icon: const Icon(Icons.table_view_rounded),
                  label: Text(
                    s.trEn(
                      'Raporu CSV (Excel Uyumlu) Olarak Dışa Aktar',
                      'Export Report as Excel-Ready CSV',
                    ),
                  ),
                ),
                const SizedBox(height: 16),

                // VAT Summary Card
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          s.trEn('KDV Özeti & Dağılımı', 'VAT Summary'),
                          style: const TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(height: 10),
                        _MetricLine(
                          label: s.trEn(
                            'Tahsil Edilen Satış KDV',
                            'Collected Sales VAT',
                          ),
                          value: AppFormatters.currency(
                            report.salesVatTotal,
                            lang,
                          ),
                        ),
                        _MetricLine(
                          label: s.trEn(
                            'İndirilecek Alış KDV',
                            'Deductible Purchase VAT',
                          ),
                          value: AppFormatters.currency(
                            report.purchaseVatTotal,
                            lang,
                          ),
                        ),
                        const Divider(),
                        _MetricLine(
                          label: report.netVatBalance >= 0
                              ? s.trEn('Ödenecek Net KDV', 'Net Payable VAT')
                              : s.trEn('Devreden KDV', 'Carried Forward VAT'),
                          value: AppFormatters.currency(
                            report.netVatBalance.abs(),
                            lang,
                          ),
                          valueColor: report.netVatBalance >= 0
                              ? AppColors.amber
                              : AppColors.emerald,
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 16),

                // Top Selling Products BarChart (Pro Feature)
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
                              s.trEn(
                                'En Çok Ciro Yapan Ürünler',
                                'Top Products by Revenue',
                              ),
                              style: const TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            if (!settings.subscriptionTier.canUseAdvancedCharts)
                              StatusPill(
                                label: 'PRO',
                                color: AppColors.primary,
                                icon: Icons.lock_outline_rounded,
                              ),
                          ],
                        ),
                        const SizedBox(height: 14),
                        if (!settings.subscriptionTier.canUseAdvancedCharts)
                          InkWell(
                            onTap: () => PaywallGate.ensureProFeature(
                              context,
                              ref,
                              featureNameTr: 'Gelişmiş Ürün Grafik Analitiği',
                              featureNameEn: 'Advanced Product Chart Analytics',
                            ),
                            child: Container(
                              padding: const EdgeInsets.all(18),
                              decoration: BoxDecoration(
                                color:
                                    AppColors.primary.withValues(alpha: 0.08),
                                borderRadius: BorderRadius.circular(14),
                              ),
                              child: Row(
                                children: [
                                  const Icon(
                                    Icons.bar_chart_rounded,
                                    color: AppColors.primary,
                                    size: 30,
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Text(
                                      s.trEn(
                                        'En çok satan ürünler grafik analizini açmak için dokunup Pro paketi demo olarak aktifleştirin.',
                                        'Tap to unlock Top Products Bar Chart with Pro plan demo activation.',
                                      ),
                                      style: const TextStyle(
                                        fontSize: 12.5,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          )
                        else if (report.soldProducts.isEmpty)
                          Text(
                            s.trEn(
                              'Seçili aralıkta ürün satışı yok.',
                              'No product sales in selected range.',
                            ),
                          )
                        else
                          SizedBox(
                            height: 205,
                            child: _TopProductsBarChart(
                              items: report.soldProducts.take(5).toList(),
                              isDark: isDark,
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 16),

                // Sold Products Breakdown List
                Text(
                  s.trEn(
                    'Satılan Ürünler & Kâr Kırılımı (${report.soldProducts.length})',
                    'Sold Products & Profit Breakdown (${report.soldProducts.length})',
                  ),
                  style: const TextStyle(
                    fontSize: 15.5,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 10),
                if (report.soldProducts.isEmpty)
                  EmptyStateView(
                    icon: Icons.analytics_outlined,
                    title: s.trEn('Satış Kaydı Yok', 'No Sold Products'),
                    subtitle: s.trEn(
                      'Seçilen tarih aralığında satılan ürün bulunmuyor.',
                      'No products were sold in the selected date window.',
                    ),
                  )
                else
                  for (final item in report.soldProducts)
                    Card(
                      margin: const EdgeInsets.only(bottom: 8),
                      child: Padding(
                        padding: const EdgeInsets.all(13),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    item.productName,
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w700,
                                      fontSize: 14,
                                    ),
                                  ),
                                ),
                                StatusPill(
                                  label: AppFormatters.quantity(
                                    item.quantitySold,
                                    item.unit,
                                  ),
                                  color: AppColors.primary,
                                ),
                              ],
                            ),
                            const SizedBox(height: 8),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Text(
                                  '${s.trEn("Net Ciro", "Revenue")}: ${AppFormatters.currency(item.revenue, lang)}',
                                  style: const TextStyle(fontSize: 12.2),
                                ),
                                Text(
                                  '${s.trEn("Kâr", "Profit")}: ${AppFormatters.currency(item.profit, lang)} (${AppFormatters.percent(item.marginPercent)})',
                                  style: const TextStyle(
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w800,
                                    color: AppColors.emerald,
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),
              ],
            ],
          ),
        );
      },
    );
  }
}

class _MetricLine extends StatelessWidget {
  final String label;
  final String value;
  final Color? valueColor;

  const _MetricLine({
    required this.label,
    required this.value,
    this.valueColor,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3.5),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label, style: const TextStyle(fontSize: 13)),
          Text(
            value,
            style: TextStyle(
              fontSize: 13.5,
              fontWeight: FontWeight.w800,
              color: valueColor,
            ),
          ),
        ],
      ),
    );
  }
}

class _TopProductsBarChart extends StatelessWidget {
  final List<SoldProductBreakdown> items;
  final bool isDark;

  const _TopProductsBarChart({required this.items, required this.isDark});

  @override
  Widget build(BuildContext context) {
    double maxRev = 100;
    for (final it in items) {
      maxRev = max(maxRev, it.revenue);
    }

    return BarChart(
      BarChartData(
        maxY: maxRev * 1.2,
        borderData: FlBorderData(show: false),
        gridData: FlGridData(
          show: true,
          drawVerticalLine: false,
          getDrawingHorizontalLine: (_) => FlLine(
            color: isDark ? AppColors.darkBorder : AppColors.lightBorder,
            strokeWidth: 1,
          ),
        ),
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
              reservedSize: 44,
              getTitlesWidget: (v, _) => Text(
                '₺${(v / 1000).toStringAsFixed(1)}B',
                style: TextStyle(
                  fontSize: 9.5,
                  color:
                      isDark ? AppColors.darkSubtext : AppColors.lightSubtext,
                ),
              ),
            ),
          ),
          bottomTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              reservedSize: 32,
              getTitlesWidget: (val, _) {
                final i = val.round();
                if (i < 0 || i >= items.length) {
                  return const SizedBox.shrink();
                }
                final shortName = items[i].productName.split(' ').take(2).join(' ');
                return Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Text(
                    shortName,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 9.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                );
              },
            ),
          ),
        ),
        barGroups: List.generate(items.length, (i) {
          final it = items[i];
          return BarChartGroupData(
            x: i,
            barRods: [
              BarChartRodData(
                toY: it.revenue,
                width: 16,
                color: AppColors.primary,
                borderRadius: const BorderRadius.vertical(
                  top: Radius.circular(6),
                ),
              ),
              BarChartRodData(
                toY: it.profit.clamp(0.0, double.infinity),
                width: 12,
                color: AppColors.emerald,
                borderRadius: const BorderRadius.vertical(
                  top: Radius.circular(6),
                ),
              ),
            ],
          );
        }),
      ),
    );
  }
}
