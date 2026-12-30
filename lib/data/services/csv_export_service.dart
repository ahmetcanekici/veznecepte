import 'dart:convert';
import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../../core/l10n/app_strings.dart';
import '../../core/security/security_service.dart';
import '../../core/utils/formatters.dart';
import '../models/report_models.dart';

class CsvExportService {
  CsvExportService._();

  static String _escape(String val) {
    // Neutralize OWASP CSV Formula / DDE injection first
    final safe = SecurityService.sanitizeCsvFormulaText(val);
    final cleaned = safe.replaceAll('"', '""');
    if (cleaned.contains(';') ||
        cleaned.contains(',') ||
        cleaned.contains('\n') ||
        cleaned.startsWith("'")) {
      return '"$cleaned"';
    }
    return cleaned;
  }

  static Future<({String filePath, String csvContent})> exportSalesReportCsv({
    required SalesReportSummary report,
    required AppLanguage lang,
  }) async {
    final s = AppStrings(lang);
    final sb = StringBuffer('\uFEFF'); // UTF-8 BOM for Excel Turkish support

    sb.writeln(
      '${_escape(s.trEn("VezneCepte Finansal Satış Raporu", "VezneCepte Financial Sales Report"))};'
      '${AppFormatters.date(report.startDate, lang)} - ${AppFormatters.date(report.endDate, lang)}',
    );
    sb.writeln();

    sb.writeln(
      '${s.trEn("Metrik", "Metric")};${s.trEn("Tutar (TRY)", "Amount (TRY)")}',
    );
    sb.writeln(
      '${s.trEn("Toplam Ciro (KDV Dahil)", "Total Revenue (Incl. VAT)")};${report.totalRevenue.toStringAsFixed(2)}',
    );
    sb.writeln(
      '${s.trEn("Net Satışlar (KDV Hariç)", "Net Sales (Excl. VAT)")};${report.netSalesExclVat.toStringAsFixed(2)}',
    );
    sb.writeln(
      '${s.trEn("Satılan Malın Maliyeti", "Cost of Goods Sold")};${report.totalCostOfGoods.toStringAsFixed(2)}',
    );
    sb.writeln(
      '${s.trEn("Brüt Kâr", "Gross Profit")};${report.grossProfit.toStringAsFixed(2)}',
    );
    sb.writeln(
      '${s.trEn("Faaliyet Giderleri", "Operating Expenses")};${report.operatingExpenses.toStringAsFixed(2)}',
    );
    sb.writeln(
      '${s.trEn("Net Kâr", "Net Profit")};${report.netProfit.toStringAsFixed(2)}',
    );
    sb.writeln(
      '${s.trEn("Brüt Kâr Marjı (%)", "Gross Margin (%)")};${report.profitMarginPercent.toStringAsFixed(2)}',
    );
    sb.writeln(
      '${s.trEn("Tahsil Edilen Satış KDV", "Collected Sales VAT")};${report.salesVatTotal.toStringAsFixed(2)}',
    );
    sb.writeln(
      '${s.trEn("İndirilecek Alış KDV", "Deductible Purchase VAT")};${report.purchaseVatTotal.toStringAsFixed(2)}',
    );
    sb.writeln();

    sb.writeln(s.trEn('SATILAN ÜRÜNLER KIRILIMI', 'SOLD PRODUCTS BREAKDOWN'));
    sb.writeln(
      [
        s.trEn('Barkod', 'Barcode'),
        s.trEn('Ürün Adı', 'Product Name'),
        s.trEn('Birim', 'Unit'),
        s.trEn('Satılan Miktar', 'Qty Sold'),
        s.trEn('Net Ciro (TRY)', 'Net Revenue (TRY)'),
        s.trEn('Maliyet (TRY)', 'Cost (TRY)'),
        s.trEn('Net Kâr (TRY)', 'Profit (TRY)'),
        s.trEn('Kâr Marjı (%)', 'Margin (%)'),
      ].join(';'),
    );

    for (final item in report.soldProducts) {
      sb.writeln(
        [
          _escape(item.barcode),
          _escape(item.productName),
          _escape(item.unit),
          item.quantitySold.toStringAsFixed(2),
          item.revenue.toStringAsFixed(2),
          item.cost.toStringAsFixed(2),
          item.profit.toStringAsFixed(2),
          item.marginPercent.toStringAsFixed(1),
        ].join(';'),
      );
    }

    final csvContent = sb.toString();
    final dir = await getTemporaryDirectory();
    final fileName =
        'veznecepte_rapor_${DateTime.now().millisecondsSinceEpoch}.csv';
    final file = File(p.join(dir.path, fileName));
    await file.writeAsBytes(utf8.encode(csvContent), flush: true);

    try {
      await SharePlus.instance.share(
        ShareParams(
          files: [XFile(file.path, mimeType: 'text/csv')],
          subject: s.trEn(
            'VezneCepte Finansal Rapor (CSV)',
            'VezneCepte Financial Report (CSV)',
          ),
        ),
      );
    } catch (_) {}

    return (filePath: file.path, csvContent: csvContent);
  }

  static Future<({String filePath, String jsonContent})> exportJsonBackup({
    required Map<String, Object?> payload,
    required AppLanguage lang,
  }) async {
    final s = AppStrings(lang);
    final jsonContent = const JsonEncoder.withIndent('  ').convert(payload);
    final dir = await getTemporaryDirectory();
    final fileName =
        'veznecepte_yedek_${DateTime.now().millisecondsSinceEpoch}.json';
    final file = File(p.join(dir.path, fileName));
    await file.writeAsBytes(utf8.encode(jsonContent), flush: true);

    try {
      await SharePlus.instance.share(
        ShareParams(
          files: [XFile(file.path, mimeType: 'application/json')],
          subject: s.trEn(
            'VezneCepte Veritabanı Yedeği (JSON)',
            'VezneCepte Database Backup (JSON)',
          ),
        ),
      );
    } catch (_) {}

    return (filePath: file.path, jsonContent: jsonContent);
  }
}
