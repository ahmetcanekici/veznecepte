import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/providers/app_settings_provider.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/formatters.dart';
import '../../core/widgets/common_widgets.dart';

/// Cashier-only Intraday Sales Summary screen.
/// Strictly hides purchase costs, profit margins, and cash/bank total vaults.
class StaffTodaySalesScreen extends ConsumerWidget {
  const StaffTodaySalesScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(stringsProvider);
    final lang = ref.watch(appSettingsProvider).language;
    final summaryAsync = ref.watch(staffTodaySummaryProvider);
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      appBar: AppBar(
        title: Text(
          s.trEn('Gün İçi Satış Özetim', 'My Intraday Sales Summary'),
        ),
      ),
      body: summaryAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text('Hata: $e')),
        data: (summary) => ListView(
          padding: const EdgeInsets.all(16),
          children: [
            // Security Guard Notice
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: AppColors.emerald.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: AppColors.emerald.withValues(alpha: 0.35),
                ),
              ),
              child: Row(
                children: [
                  const Icon(
                    Icons.verified_user_outlined,
                    color: AppColors.emerald,
                    size: 20,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      s.staffSecurityNote,
                      style: TextStyle(
                        fontSize: 12,
                        color: isDark ? AppColors.darkText : AppColors.lightText,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                Expanded(
                  child: SizedBox(
                    height: 112,
                    child: FintechKpiCard(
                      title: s.trEn('Bugünkü Satış Adedi', 'Today Sales Count'),
                      value: '${summary.count}',
                      subtitle: AppFormatters.date(DateTime.now(), lang),
                      icon: Icons.receipt_long_rounded,
                      accentColor: AppColors.primary,
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: SizedBox(
                    height: 112,
                    child: FintechKpiCard(
                      title: s.trEn('Bugünkü Satış Tutarı', 'Today Sales Total'),
                      value: AppFormatters.currency(summary.totalAmount, lang),
                      subtitle: s.trEn('KDV Dahil', 'Incl. VAT'),
                      icon: Icons.point_of_sale_rounded,
                      accentColor: AppColors.emerald,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 18),
            Text(
              s.trEn('Bugün Kesilen Satış Fişleri', 'Today\'s Sales Receipts'),
              style: const TextStyle(
                fontSize: 15.5,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 10),
            if (summary.invoices.isEmpty)
              EmptyStateView(
                icon: Icons.receipt_outlined,
                title: s.trEn(
                  'Bugün Henüz Satış Yapılmadı',
                  'No Sales Recorded Today Yet',
                ),
                subtitle: s.trEn(
                  'Hızlı POS sekmesinden barkod okutarak ilk satışı gerçekleştirebilirsiniz.',
                  'Switch to the POS tab and scan a barcode to ring up your first sale.',
                ),
              )
            else
              for (final inv in summary.invoices)
                Card(
                  margin: const EdgeInsets.only(bottom: 10),
                  child: ListTile(
                    leading: CircleAvatar(
                      backgroundColor:
                          AppColors.emerald.withValues(alpha: 0.14),
                      child: const Icon(
                        Icons.shopping_bag_outlined,
                        color: AppColors.emerald,
                        size: 20,
                      ),
                    ),
                    title: Text(
                      inv.invoiceNo,
                      style: const TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 13.8,
                      ),
                    ),
                    subtitle: Text(
                      '${inv.contactName ?? "-"} • ${s.paymentMethodLabel(inv.paymentMethod)}\n'
                      '${AppFormatters.dateTime(inv.createdAt, lang)}',
                      style: const TextStyle(fontSize: 11.8),
                    ),
                    isThreeLine: true,
                    trailing: Text(
                      AppFormatters.currency(inv.grandTotal, lang),
                      style: const TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 14.5,
                        color: AppColors.primary,
                      ),
                    ),
                  ),
                ),
          ],
        ),
      ),
    );
  }
}
