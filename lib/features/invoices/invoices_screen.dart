import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/providers/app_settings_provider.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/formatters.dart';
import '../../core/widgets/common_widgets.dart';
import '../pos/pos_screen.dart';
import 'invoice_detail_screen.dart';

class InvoicesScreen extends ConsumerStatefulWidget {
  const InvoicesScreen({super.key});

  @override
  ConsumerState<InvoicesScreen> createState() => _InvoicesScreenState();
}

class _InvoicesScreenState extends ConsumerState<InvoicesScreen> {
  final TextEditingController _searchCtrl = TextEditingController();
  String _search = '';
  String _typeFilter = 'all'; // 'all', 'sale', 'purchase', 'return_sale'
  DateTimeRange? _dateRange;

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = ref.watch(stringsProvider);
    final lang = ref.watch(appSettingsProvider).language;
    final invoicesAsync = ref.watch(allInvoicesProvider);

    return Scaffold(
      appBar: AppBar(
        title: Text(s.modInvoices),
        actions: [
          IconButton(
            tooltip: s.trEn('Tarih Aralığı Seç', 'Filter by Date Range'),
            onPressed: () async {
              final picked = await showDateRangePicker(
                context: context,
                firstDate: DateTime.now().subtract(const Duration(days: 365)),
                lastDate: DateTime.now().add(const Duration(days: 30)),
                initialDateRange: _dateRange,
              );
              if (picked != null) setState(() => _dateRange = picked);
            },
            icon: Icon(
              Icons.date_range_rounded,
              color: _dateRange != null ? AppColors.primary : null,
            ),
          ),
          if (_dateRange != null)
            IconButton(
              tooltip: s.reset,
              onPressed: () => setState(() => _dateRange = null),
              icon: const Icon(Icons.filter_alt_off_rounded),
            ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        heroTag: 'fab_invoices_new',
        onPressed: () => Navigator.of(context).push(
          MaterialPageRoute<void>(builder: (_) => const PosScreen()),
        ),
        icon: const Icon(Icons.add_rounded),
        label: Text(s.trEn('Yeni Fatura / POS', 'New Invoice')),
      ),
      body: Column(
        children: [
          Container(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 10),
            color: Theme.of(context).appBarTheme.backgroundColor,
            child: Column(
              children: [
                TextField(
                  controller: _searchCtrl,
                  onChanged: (v) => setState(() => _search = v),
                  decoration: InputDecoration(
                    hintText: s.trEn(
                      'Fatura no veya cari adı ara...',
                      'Search invoice number or contact...',
                    ),
                    prefixIcon: const Icon(Icons.search_rounded),
                  ),
                ),
                const SizedBox(height: 10),
                SizedBox(
                  height: 36,
                  child: ListView(
                    scrollDirection: Axis.horizontal,
                    children: [
                      FilterChip(
                        label: Text(s.all),
                        selected: _typeFilter == 'all',
                        onSelected: (_) => setState(() => _typeFilter = 'all'),
                      ),
                      const SizedBox(width: 8),
                      FilterChip(
                        label: Text(s.trEn('Satış Faturaları', 'Sales')),
                        selected: _typeFilter == 'sale',
                        onSelected: (_) => setState(() => _typeFilter = 'sale'),
                      ),
                      const SizedBox(width: 8),
                      FilterChip(
                        label: Text(s.trEn('Alış Faturaları', 'Purchases')),
                        selected: _typeFilter == 'purchase',
                        onSelected: (_) =>
                            setState(() => _typeFilter = 'purchase'),
                      ),
                      const SizedBox(width: 8),
                      FilterChip(
                        label: Text(s.trEn('İade Faturaları', 'Returns')),
                        selected: _typeFilter == 'return_sale',
                        onSelected: (_) =>
                            setState(() => _typeFilter = 'return_sale'),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: invoicesAsync.when(
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (e, _) => Center(child: Text('Hata: $e')),
              data: (invoices) {
                final filtered = invoices.where((inv) {
                  if (_typeFilter != 'all' && inv.type != _typeFilter) {
                    return false;
                  }
                  if (_search.trim().isNotEmpty) {
                    final q = _search.trim().toLowerCase();
                    if (!inv.invoiceNo.toLowerCase().contains(q) &&
                        !(inv.contactName ?? '').toLowerCase().contains(q)) {
                      return false;
                    }
                  }
                  if (_dateRange != null) {
                    final sDay = DateTime(
                      _dateRange!.start.year,
                      _dateRange!.start.month,
                      _dateRange!.start.day,
                    );
                    final eDay = DateTime(
                      _dateRange!.end.year,
                      _dateRange!.end.month,
                      _dateRange!.end.day,
                      23,
                      59,
                      59,
                    );
                    if (inv.createdAt.isBefore(sDay) ||
                        inv.createdAt.isAfter(eDay)) {
                      return false;
                    }
                  }
                  return true;
                }).toList();

                if (filtered.isEmpty) {
                  return EmptyStateView(
                    icon: Icons.receipt_long_outlined,
                    title: s.trEn('Fatura Bulunamadı', 'No Invoices Found'),
                    subtitle: s.trEn(
                      'Seçili filtreye uygun satış, alış veya iade faturası yok.',
                      'No sales, purchase, or return invoices match your filter.',
                    ),
                  );
                }

                return ListView.separated(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 96),
                  itemCount: filtered.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 10),
                  itemBuilder: (ctx, idx) {
                    final inv = filtered[idx];
                    final accent = switch (inv.type) {
                      'purchase' => AppColors.secondary,
                      'return_sale' => AppColors.rose,
                      _ => AppColors.emerald,
                    };

                    return Card(
                      clipBehavior: Clip.antiAlias,
                      child: ListTile(
                        onTap: () => Navigator.of(context).push(
                          MaterialPageRoute<void>(
                            builder: (_) =>
                                InvoiceDetailScreen(invoiceId: inv.id!),
                          ),
                        ),
                        leading: CircleAvatar(
                          backgroundColor: accent.withValues(alpha: 0.14),
                          child: Icon(
                            inv.type == 'purchase'
                                ? Icons.local_shipping_outlined
                                : (inv.type == 'return_sale'
                                    ? Icons.assignment_return_outlined
                                    : Icons.receipt_long_rounded),
                            color: accent,
                            size: 20,
                          ),
                        ),
                        title: Text(
                          inv.invoiceNo,
                          style: const TextStyle(
                            fontWeight: FontWeight.w800,
                            fontSize: 14,
                          ),
                        ),
                        subtitle: Text(
                          '${inv.contactName ?? "-"}\n'
                          '${AppFormatters.dateTime(inv.createdAt, lang)} • ${s.paymentMethodLabel(inv.paymentMethod)}',
                          style: const TextStyle(fontSize: 11.8),
                        ),
                        isThreeLine: true,
                        trailing: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            Text(
                              AppFormatters.currency(inv.grandTotal, lang),
                              style: TextStyle(
                                fontWeight: FontWeight.w800,
                                fontSize: 14.5,
                                color: accent,
                              ),
                            ),
                            StatusPill(
                              label: inv.isFullyPaid
                                  ? s.trEn('Ödendi', 'Paid')
                                  : s.trEn('Vadeli', 'Open'),
                              color: inv.isFullyPaid
                                  ? AppColors.emerald
                                  : AppColors.amber,
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}
