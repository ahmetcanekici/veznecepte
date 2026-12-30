import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/providers/app_settings_provider.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/formatters.dart';
import '../../core/widgets/common_widgets.dart';
import '../../data/models/invoice_model.dart';
import '../../data/models/product_model.dart';
import '../../data/repositories/erp_repository.dart';
import '../../data/services/pdf_report_service.dart';
import '../subscription/paywall_screen.dart';

class InvoiceDetailScreen extends ConsumerWidget {
  final int invoiceId;

  const InvoiceDetailScreen({super.key, required this.invoiceId});

  Future<void> _createReturnInvoice(
    BuildContext context,
    WidgetRef ref,
    InvoiceModel original,
  ) async {
    final s = ref.read(stringsProvider);
    final confirm = await showConfirmDeleteDialog(
      context,
      strings: s,
      title: s.trEn('Satış İade Faturası Kes', 'Issue Sales Return Invoice'),
      message: s.trEn(
        '${original.invoiceNo} numaralı satış için tam iade faturası oluşturulacak, ürünler stoğa geri girecek ve ödeme bakiyeden düşülecek. Onaylıyor musunuz?',
        'Create a full sales return invoice for ${original.invoiceNo}? Stock and balances will be reversed atomically.',
      ),
    );
    if (!confirm || !context.mounted) return;

    final repo = ref.read(erpRepositoryProvider);
    final draftLines = <CartDraftLine>[];
    for (final it in original.items) {
      final prod = await repo.getProductById(it.productId) ??
          ProductModel(
            id: it.productId,
            name: it.productName,
            barcode: it.barcode,
            unit: it.unit,
            purchasePrice: it.unitCost,
            salePrice: it.unitPrice,
            vatRate: it.vatRate,
            stockQuantity: 0,
            criticalStock: 5,
            createdAt: DateTime.now(),
          );
      draftLines.add(
        CartDraftLine(
          product: prod,
          quantity: it.quantity,
          unitPrice: it.unitPrice,
          lineDiscount: it.discountAmount,
        ),
      );
    }

    final returnMethod = original.paymentMethod == 'split'
        ? 'cash'
        : original.paymentMethod;

    final createdReturn = await repo.createInvoiceTransaction(
      type: 'return_sale',
      contactId: original.contactId,
      lines: draftLines,
      paymentMethod: returnMethod,
      notes: '${original.invoiceNo} İadesi',
      createdByRole: ref.read(appSettingsProvider).activeRole.name,
    );

    if (!context.mounted) return;
    AppSnackBar.showSuccess(
      context,
      s.trEn(
        'İade faturası (${createdReturn.invoiceNo}) oluşturuldu.',
        'Sales return (${createdReturn.invoiceNo}) created.',
      ),
    );
    Navigator.of(context).pushReplacement(
      MaterialPageRoute<void>(
        builder: (_) => InvoiceDetailScreen(invoiceId: createdReturn.id!),
      ),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.watch(dbRevisionProvider);
    final s = ref.watch(stringsProvider);
    final settings = ref.watch(appSettingsProvider);
    final lang = settings.language;
    final repo = ref.watch(erpRepositoryProvider);

    return FutureBuilder<InvoiceModel?>(
      future: repo.getInvoiceDetail(invoiceId),
      builder: (context, snap) {
        if (!snap.hasData) {
          return const Scaffold(
            body: Center(child: CircularProgressIndicator()),
          );
        }
        final inv = snap.data;
        if (inv == null) {
          return Scaffold(appBar: AppBar(), body: const SizedBox.shrink());
        }

        // VAT Breakdown by rate
        final vatByRate = <double, ({double base, double vat})>{};
        for (final it in inv.items) {
          final prev = vatByRate[it.vatRate] ?? (base: 0.0, vat: 0.0);
          vatByRate[it.vatRate] = (
            base: prev.base + it.netExclVat,
            vat: prev.vat + it.vatAmount,
          );
        }

        return Scaffold(
          appBar: AppBar(
            title: Text(inv.invoiceNo),
            actions: [
              IconButton(
                tooltip: s.sharePdf,
                onPressed: () async {
                  final ok = await PaywallGate.ensureProFeature(
                    context,
                    ref,
                    featureNameTr: 'PDF Fatura Oluşturma',
                    featureNameEn: 'PDF Invoice Generation',
                  );
                  if (!ok || !context.mounted) return;
                  await Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => PdfDocumentPreviewScreen(
                        title: inv.invoiceNo,
                        pdfFileName: '${inv.invoiceNo}.pdf',
                        buildBytes: () => PdfReportService.buildInvoicePdf(
                          invoice: inv,
                          lang: lang,
                          company: settings.companyProfile,
                        ),
                      ),
                    ),
                  );
                },
                icon: const Icon(Icons.picture_as_pdf_rounded),
              ),
            ],
          ),
          body: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              // Header Card
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          StatusPill(
                            label: s.invoiceTypeLabel(inv.type),
                            color: inv.type == 'purchase'
                                ? AppColors.secondary
                                : (inv.type == 'return_sale'
                                    ? AppColors.rose
                                    : AppColors.emerald),
                          ),
                          Text(
                            AppFormatters.dateTime(inv.createdAt, lang),
                            style: const TextStyle(
                              fontSize: 12,
                              color: AppColors.lightSubtext,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      Text(
                        inv.contactName ?? '-',
                        style: const TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      if ((inv.contactTaxNo ?? '').isNotEmpty)
                        Text(
                          'VKN/TCKN: ${inv.contactTaxNo}',
                          style: const TextStyle(
                            fontSize: 12,
                            color: AppColors.lightSubtext,
                          ),
                        ),
                      const Divider(height: 20),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            '${s.trEn("Ödeme", "Payment")}: ${s.paymentMethodLabel(inv.paymentMethod)}',
                            style: const TextStyle(
                              fontSize: 12.8,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          if (inv.dueDate != null)
                            Text(
                              '${s.trEn("Vade", "Due")}: ${AppFormatters.date(inv.dueDate!, lang)}',
                              style: const TextStyle(
                                fontSize: 12.5,
                                color: AppColors.amber,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 14),

              // Line Items
              Text(
                s.trEn(
                  'Fatura Kalemleri (${inv.items.length})',
                  'Invoice Items (${inv.items.length})',
                ),
                style: const TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 8),
              for (final it in inv.items)
                Card(
                  margin: const EdgeInsets.only(bottom: 8),
                  child: ListTile(
                    title: Text(
                      it.productName,
                      style: const TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 13.8,
                      ),
                    ),
                    subtitle: Text(
                      '${AppFormatters.quantity(it.quantity, it.unit)} x ${AppFormatters.currency(it.unitPrice, lang)} • KDV %${it.vatRate.toStringAsFixed(0)}'
                      '${it.discountAmount > 0 ? " • İsk: -${AppFormatters.currency(it.discountAmount, lang)}" : ""}',
                      style: const TextStyle(fontSize: 11.8),
                    ),
                    trailing: Text(
                      AppFormatters.currency(it.lineTotal, lang),
                      style: const TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 14.5,
                        color: AppColors.primary,
                      ),
                    ),
                  ),
                ),
              const SizedBox(height: 12),

              // VAT Distribution & Grand Totals Card
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        s.trEn('KDV Dağılımı & Toplamlar', 'VAT Distribution & Totals'),
                        style: const TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 14,
                        ),
                      ),
                      const SizedBox(height: 10),
                      _DetailRow(
                        label: s.trEn('Ara Toplam', 'Subtotal'),
                        value: AppFormatters.currency(inv.subtotal, lang),
                      ),
                      if (inv.discountTotal > 0)
                        _DetailRow(
                          label: s.trEn('İskonto Toplamı', 'Discount Total'),
                          value:
                              '-${AppFormatters.currency(inv.discountTotal, lang)}',
                          valueColor: AppColors.rose,
                        ),
                      for (final e in vatByRate.entries)
                        _DetailRow(
                          label:
                              'KDV %${e.key.toStringAsFixed(0)} (${s.trEn("Matrah", "Base")}: ${AppFormatters.currency(e.value.base, lang)})',
                          value: AppFormatters.currency(e.value.vat, lang),
                        ),
                      const Divider(height: 20),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            s.trEn('GENEL TOPLAM', 'GRAND TOTAL'),
                            style: const TextStyle(
                              fontWeight: FontWeight.w900,
                              fontSize: 15.5,
                            ),
                          ),
                          Text(
                            AppFormatters.currency(inv.grandTotal, lang),
                            style: const TextStyle(
                              fontWeight: FontWeight.w900,
                              fontSize: 20,
                              color: AppColors.primary,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 16),

              // Action Buttons: PDF + Sales Return
              FilledButton.icon(
                onPressed: () async {
                  final ok = await PaywallGate.ensureProFeature(
                    context,
                    ref,
                    featureNameTr: 'PDF Fatura Oluşturma',
                    featureNameEn: 'PDF Invoice Generation',
                  );
                  if (!ok || !context.mounted) return;
                  await Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => PdfDocumentPreviewScreen(
                        title: inv.invoiceNo,
                        pdfFileName: '${inv.invoiceNo}.pdf',
                        buildBytes: () => PdfReportService.buildInvoicePdf(
                          invoice: inv,
                          lang: lang,
                          company: settings.companyProfile,
                        ),
                      ),
                    ),
                  );
                },
                icon: const Icon(Icons.picture_as_pdf_rounded),
                label: Text(s.sharePdf),
              ),
              if (inv.type == 'sale') ...[
                const SizedBox(height: 10),
                OutlinedButton.icon(
                  onPressed: () => _createReturnInvoice(context, ref, inv),
                  icon: const Icon(
                    Icons.assignment_return_outlined,
                    color: AppColors.rose,
                  ),
                  label: Text(
                    s.trEn(
                      'Bu Satış İçin İade Faturası Oluştur',
                      'Create Sales Return Invoice',
                    ),
                    style: const TextStyle(color: AppColors.rose),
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

class _DetailRow extends StatelessWidget {
  final String label;
  final String value;
  final Color? valueColor;

  const _DetailRow({
    required this.label,
    required this.value,
    this.valueColor,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Expanded(
            child: Text(label, style: const TextStyle(fontSize: 12.8)),
          ),
          Text(
            value,
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w700,
              color: valueColor,
            ),
          ),
        ],
      ),
    );
  }
}
