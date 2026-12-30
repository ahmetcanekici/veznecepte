import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';

import '../../core/l10n/app_strings.dart';
import '../../core/providers/app_settings_provider.dart';
import '../../core/utils/formatters.dart';
import '../models/contact_model.dart';
import '../models/invoice_model.dart';

class PdfReportService {
  PdfReportService._();

  static pw.Font? _regularFont;
  static pw.Font? _boldFont;

  static Future<(pw.Font, pw.Font)> _loadUnicodeFonts() async {
    if (_regularFont != null && _boldFont != null) {
      return (_regularFont!, _boldFont!);
    }
    final regData = await rootBundle.load('assets/fonts/Roboto-Regular.ttf');
    final boldData = await rootBundle.load('assets/fonts/Roboto-Bold.ttf');
    _regularFont = pw.Font.ttf(regData);
    _boldFont = pw.Font.ttf(boldData);
    return (_regularFont!, _boldFont!);
  }

  static Future<Uint8List> buildInvoicePdf({
    required InvoiceModel invoice,
    required AppLanguage lang,
    CompanyProfile company = const CompanyProfile(),
  }) async {
    final (reg, bold) = await _loadUnicodeFonts();
    final s = AppStrings(lang);
    final doc = pw.Document(
      theme: pw.ThemeData.withFont(base: reg, bold: bold),
    );

    const indigo = PdfColor.fromInt(0xFF4F46E5);
    const slate = PdfColor.fromInt(0xFF0F172A);
    const muted = PdfColor.fromInt(0xFF64748B);
    const lightBg = PdfColor.fromInt(0xFFF8FAFC);
    const borderCol = PdfColor.fromInt(0xFFE2E8F0);

    final vatByRate = <double, double>{};
    for (final item in invoice.items) {
      vatByRate[item.vatRate] = (vatByRate[item.vatRate] ?? 0) + item.vatAmount;
    }

    final issuerTitle =
        company.name.trim().isEmpty ? 'VezneCepte ERP' : company.name.trim();

    doc.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(32),
        build: (context) => [
          pw.Row(
            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              pw.Expanded(
                child: pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: [
                    pw.Text(
                      issuerTitle,
                      style: pw.TextStyle(
                        fontSize: 20,
                        fontWeight: pw.FontWeight.bold,
                        color: indigo,
                      ),
                    ),
                    pw.SizedBox(height: 3),
                    if (company.taxNo.isNotEmpty)
                      pw.Text(
                        '${s.trEn("VKN/TCKN", "Tax ID")}: ${company.taxNo}',
                        style: const pw.TextStyle(fontSize: 9, color: muted),
                      ),
                    if (company.phone.isNotEmpty)
                      pw.Text(
                        '${s.trEn("Tel", "Phone")}: ${company.phone}',
                        style: const pw.TextStyle(fontSize: 9, color: muted),
                      ),
                    if (company.address.isNotEmpty)
                      pw.Text(
                        company.address,
                        style: const pw.TextStyle(fontSize: 9, color: muted),
                      )
                    else
                      pw.Text(
                        s.trEn(
                          'Ticari Satış, Stok & Finans Yönetim Sistemi',
                          'Commercial Sales, Inventory & Finance Suite',
                        ),
                        style: const pw.TextStyle(fontSize: 9.5, color: muted),
                      ),
                  ],
                ),
              ),
              pw.SizedBox(width: 16),
              pw.Container(
                padding: const pw.EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 10,
                ),
                decoration: pw.BoxDecoration(
                  color: lightBg,
                  borderRadius: pw.BorderRadius.circular(8),
                  border: pw.Border.all(color: borderCol),
                ),
                child: pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.end,
                  children: [
                    pw.Text(
                      s.invoiceTypeLabel(invoice.type).toUpperCase(),
                      style: pw.TextStyle(
                        fontSize: 11,
                        fontWeight: pw.FontWeight.bold,
                        color: indigo,
                      ),
                    ),
                    pw.SizedBox(height: 3),
                    pw.Text(
                      invoice.invoiceNo,
                      style: pw.TextStyle(
                        fontSize: 13,
                        fontWeight: pw.FontWeight.bold,
                        color: slate,
                      ),
                    ),
                    pw.SizedBox(height: 2),
                    pw.Text(
                      AppFormatters.dateTime(invoice.createdAt, lang),
                      style: const pw.TextStyle(fontSize: 9, color: muted),
                    ),
                  ],
                ),
              ),
            ],
          ),
          pw.SizedBox(height: 20),

          pw.Container(
            padding: const pw.EdgeInsets.all(14),
            decoration: pw.BoxDecoration(
              color: lightBg,
              borderRadius: pw.BorderRadius.circular(8),
              border: pw.Border.all(color: borderCol),
            ),
            child: pw.Row(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                pw.Expanded(
                  flex: 3,
                  child: pw.Column(
                    crossAxisAlignment: pw.CrossAxisAlignment.start,
                    children: [
                      pw.Text(
                        s.trEn('CARİ BİLGİLERİ', 'PARTY DETAILS'),
                        style: pw.TextStyle(
                          fontSize: 8.5,
                          fontWeight: pw.FontWeight.bold,
                          color: muted,
                        ),
                      ),
                      pw.SizedBox(height: 4),
                      pw.Text(
                        invoice.contactName ?? '-',
                        style: pw.TextStyle(
                          fontSize: 12,
                          fontWeight: pw.FontWeight.bold,
                          color: slate,
                        ),
                      ),
                      if ((invoice.contactTaxNo ?? '').isNotEmpty)
                        pw.Text(
                          '${s.trEn("Vergi/TCKN", "Tax ID")}: ${invoice.contactTaxNo}',
                          style: const pw.TextStyle(fontSize: 9.5, color: muted),
                        ),
                      if ((invoice.contactPhone ?? '').isNotEmpty)
                        pw.Text(
                          '${s.trEn("Tel", "Phone")}: ${invoice.contactPhone}',
                          style: const pw.TextStyle(fontSize: 9.5, color: muted),
                        ),
                      if ((invoice.contactAddress ?? '').isNotEmpty)
                        pw.Text(
                          invoice.contactAddress!,
                          style: const pw.TextStyle(fontSize: 9, color: muted),
                        ),
                    ],
                  ),
                ),
                pw.SizedBox(width: 16),
                pw.Expanded(
                  flex: 2,
                  child: pw.Column(
                    crossAxisAlignment: pw.CrossAxisAlignment.end,
                    children: [
                      pw.Text(
                        s.trEn('ÖDEME DETAYI', 'PAYMENT DETAILS'),
                        style: pw.TextStyle(
                          fontSize: 8.5,
                          fontWeight: pw.FontWeight.bold,
                          color: muted,
                        ),
                      ),
                      pw.SizedBox(height: 4),
                      pw.Text(
                        s.paymentMethodLabel(invoice.paymentMethod),
                        style: pw.TextStyle(
                          fontSize: 10.5,
                          fontWeight: pw.FontWeight.bold,
                          color: slate,
                        ),
                      ),
                      pw.Text(
                        '${s.trEn("Ödenen", "Paid")}: ${AppFormatters.currency(invoice.paidAmount, lang)}',
                        style: const pw.TextStyle(fontSize: 9.5, color: muted),
                      ),
                      if (invoice.dueDate != null)
                        pw.Text(
                          '${s.trEn("Vade Tarihi", "Due Date")}: ${AppFormatters.date(invoice.dueDate!, lang)}',
                          style: const pw.TextStyle(fontSize: 9.5, color: muted),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          pw.SizedBox(height: 18),

          pw.TableHelper.fromTextArray(
            headerStyle: pw.TextStyle(
              fontSize: 9,
              fontWeight: pw.FontWeight.bold,
              color: PdfColors.white,
            ),
            headerDecoration: const pw.BoxDecoration(color: indigo),
            cellStyle: const pw.TextStyle(fontSize: 9, color: slate),
            cellPadding: const pw.EdgeInsets.symmetric(
              horizontal: 7,
              vertical: 6,
            ),
            border: pw.TableBorder.all(color: borderCol, width: 0.6),
            headers: [
              '#',
              s.trEn('Ürün / Barkod', 'Product / Barcode'),
              s.trEn('Miktar', 'Qty'),
              s.trEn('Birim Fiyat', 'Unit Price'),
              s.trEn('İskonto', 'Discount'),
              'KDV',
              s.trEn('Toplam', 'Total'),
            ],
            data: List.generate(invoice.items.length, (index) {
              final it = invoice.items[index];
              return [
                '${index + 1}',
                '${it.productName}\n(${it.barcode})',
                AppFormatters.quantity(it.quantity, it.unit),
                AppFormatters.currency(it.unitPrice, lang),
                AppFormatters.currency(it.discountAmount, lang),
                '%${it.vatRate.toStringAsFixed(0)}',
                AppFormatters.currency(it.lineTotal, lang),
              ];
            }),
          ),
          pw.SizedBox(height: 18),

          pw.Row(
            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              pw.Expanded(
                child: invoice.notes.isNotEmpty
                    ? pw.Container(
                        padding: const pw.EdgeInsets.all(10),
                        decoration: pw.BoxDecoration(
                          border: pw.Border.all(color: borderCol),
                          borderRadius: pw.BorderRadius.circular(6),
                        ),
                        child: pw.Text(
                          '${s.trEn("Not", "Note")}: ${invoice.notes}',
                          style: const pw.TextStyle(fontSize: 9, color: muted),
                        ),
                      )
                    : pw.SizedBox(),
              ),
              pw.SizedBox(width: 24),
              pw.Container(
                width: 220,
                padding: const pw.EdgeInsets.all(12),
                decoration: pw.BoxDecoration(
                  color: lightBg,
                  borderRadius: pw.BorderRadius.circular(8),
                  border: pw.Border.all(color: borderCol),
                ),
                child: pw.Column(
                  children: [
                    _pdfTotalRow(
                      s.trEn('Ara Toplam', 'Subtotal'),
                      AppFormatters.currency(invoice.subtotal, lang),
                    ),
                    if (invoice.discountTotal > 0)
                      _pdfTotalRow(
                        s.trEn('Toplam İskonto', 'Total Discount'),
                        '-${AppFormatters.currency(invoice.discountTotal, lang)}',
                      ),
                    for (final entry in vatByRate.entries)
                      _pdfTotalRow(
                        'KDV (%${entry.key.toStringAsFixed(0)})',
                        AppFormatters.currency(entry.value, lang),
                      ),
                    pw.Divider(color: borderCol),
                    pw.Row(
                      mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                      children: [
                        pw.Text(
                          s.trEn('GENEL TOPLAM', 'GRAND TOTAL'),
                          style: pw.TextStyle(
                            fontSize: 11,
                            fontWeight: pw.FontWeight.bold,
                            color: indigo,
                          ),
                        ),
                        pw.Text(
                          AppFormatters.currency(invoice.grandTotal, lang),
                          style: pw.TextStyle(
                            fontSize: 12,
                            fontWeight: pw.FontWeight.bold,
                            color: indigo,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
          pw.SizedBox(height: 30),
          pw.Divider(color: borderCol),
          pw.Text(
            s.trEn(
              'Bu belge $issuerTitle (VezneCepte ERP) tarafından elektronik olarak üretilmiştir.',
              'Generated electronically by $issuerTitle (VezneCepte ERP).',
            ),
            style: const pw.TextStyle(fontSize: 8.5, color: muted),
          ),
        ],
      ),
    );

    return doc.save();
  }

  static Future<Uint8List> buildContactStatementPdf({
    required ContactModel contact,
    required List<ContactTransactionModel> transactions,
    required AppLanguage lang,
    CompanyProfile company = const CompanyProfile(),
  }) async {
    final (reg, bold) = await _loadUnicodeFonts();
    final s = AppStrings(lang);
    final doc = pw.Document(
      theme: pw.ThemeData.withFont(base: reg, bold: bold),
    );

    const indigo = PdfColor.fromInt(0xFF4F46E5);
    const slate = PdfColor.fromInt(0xFF0F172A);
    const muted = PdfColor.fromInt(0xFF64748B);
    const lightBg = PdfColor.fromInt(0xFFF8FAFC);
    const borderCol = PdfColor.fromInt(0xFFE2E8F0);
    final issuerTitle =
        company.name.trim().isEmpty ? 'VezneCepte ERP' : company.name.trim();

    doc.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(32),
        build: (ctx) => [
          pw.Row(
            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
            children: [
              pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: [
                  pw.Text(
                    issuerTitle,
                    style: pw.TextStyle(
                      fontSize: 19,
                      fontWeight: pw.FontWeight.bold,
                      color: indigo,
                    ),
                  ),
                  pw.Text(
                    s.trEn('CARİ HESAP EKSTRESİ', 'ACCOUNT STATEMENT'),
                    style: pw.TextStyle(
                      fontSize: 12,
                      fontWeight: pw.FontWeight.bold,
                      color: slate,
                    ),
                  ),
                ],
              ),
              pw.Text(
                '${s.trEn("Düzenleme", "Issued")}: ${AppFormatters.dateTime(DateTime.now(), lang)}',
                style: const pw.TextStyle(fontSize: 9, color: muted),
              ),
            ],
          ),
          pw.SizedBox(height: 16),
          pw.Container(
            padding: const pw.EdgeInsets.all(14),
            decoration: pw.BoxDecoration(
              color: lightBg,
              borderRadius: pw.BorderRadius.circular(8),
              border: pw.Border.all(color: borderCol),
            ),
            child: pw.Row(
              mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
              children: [
                pw.Expanded(
                  child: pw.Column(
                    crossAxisAlignment: pw.CrossAxisAlignment.start,
                    children: [
                      pw.Text(
                        contact.name,
                        style: pw.TextStyle(
                          fontSize: 13,
                          fontWeight: pw.FontWeight.bold,
                          color: slate,
                        ),
                      ),
                      if (contact.phone.isNotEmpty)
                        pw.Text(
                          'Tel: ${contact.phone}',
                          style: const pw.TextStyle(fontSize: 9.5, color: muted),
                        ),
                      if (contact.taxNo.isNotEmpty)
                        pw.Text(
                          'VKN/TCKN: ${contact.taxNo}',
                          style: const pw.TextStyle(fontSize: 9.5, color: muted),
                        ),
                    ],
                  ),
                ),
                pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.end,
                  children: [
                    pw.Text(
                      s.trEn('GÜNCEL NET BAKİYE', 'CURRENT NET BALANCE'),
                      style: pw.TextStyle(
                        fontSize: 8.5,
                        fontWeight: pw.FontWeight.bold,
                        color: muted,
                      ),
                    ),
                    pw.SizedBox(height: 3),
                    pw.Text(
                      AppFormatters.currency(contact.balance, lang),
                      style: pw.TextStyle(
                        fontSize: 15,
                        fontWeight: pw.FontWeight.bold,
                        color: indigo,
                      ),
                    ),
                    if (contact.isOverdue)
                      pw.Text(
                        s.trEn(
                          '${contact.overdueDays()} Gün Vadesi Geçmiş',
                          '${contact.overdueDays()} Days Overdue',
                        ),
                        style: const pw.TextStyle(
                          fontSize: 9,
                          color: PdfColors.red700,
                        ),
                      ),
                  ],
                ),
              ],
            ),
          ),
          pw.SizedBox(height: 18),
          pw.TableHelper.fromTextArray(
            headerStyle: pw.TextStyle(
              fontSize: 9,
              fontWeight: pw.FontWeight.bold,
              color: PdfColors.white,
            ),
            headerDecoration: const pw.BoxDecoration(color: indigo),
            cellStyle: const pw.TextStyle(fontSize: 8.8, color: slate),
            cellPadding: const pw.EdgeInsets.symmetric(
              horizontal: 7,
              vertical: 6,
            ),
            border: pw.TableBorder.all(color: borderCol, width: 0.6),
            headers: [
              s.trEn('Tarih', 'Date'),
              s.trEn('İşlem', 'Type'),
              s.trEn('Açıklama', 'Description'),
              s.trEn('Tutar', 'Amount'),
              s.trEn('Bakiye', 'Balance'),
            ],
            data: transactions.map((tx) {
              final typeLabel = switch (tx.type) {
                'debit' => s.trEn('Borçlandırma', 'Debit (Sale)'),
                'credit' => s.trEn('Alacaklandırma', 'Credit (Purchase)'),
                'collection' => s.trEn('Tahsilat', 'Collection'),
                'payment' => s.trEn('Ödeme', 'Payment'),
                _ => tx.type,
              };
              return [
                AppFormatters.dateTime(tx.createdAt, lang),
                typeLabel,
                tx.description,
                AppFormatters.currency(tx.amount, lang),
                AppFormatters.currency(tx.balanceAfter, lang),
              ];
            }).toList(),
          ),
        ],
      ),
    );

    return doc.save();
  }

  static pw.Widget _pdfTotalRow(String label, String value) {
    return pw.Padding(
      padding: const pw.EdgeInsets.symmetric(vertical: 2.5),
      child: pw.Row(
        mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
        children: [
          pw.Text(label, style: const pw.TextStyle(fontSize: 9.5)),
          pw.Text(
            value,
            style: pw.TextStyle(fontSize: 9.5, fontWeight: pw.FontWeight.bold),
          ),
        ],
      ),
    );
  }
}

class PdfDocumentPreviewScreen extends StatelessWidget {
  final String title;
  final String pdfFileName;
  final Future<Uint8List> Function() buildBytes;

  const PdfDocumentPreviewScreen({
    super.key,
    required this.title,
    required this.pdfFileName,
    required this.buildBytes,
  });

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(title)),
      body: PdfPreview(
        build: (_) => buildBytes(),
        pdfFileName: pdfFileName,
        canChangePageFormat: false,
        canChangeOrientation: false,
        canDebug: false,
        allowPrinting: true,
        allowSharing: true,
      ),
    );
  }
}
