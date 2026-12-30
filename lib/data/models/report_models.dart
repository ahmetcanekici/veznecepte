import 'contact_model.dart';
import 'product_model.dart';

enum DashboardPeriod { daily, weekly, monthly }

class DailyTrendPoint {
  final String label;
  final DateTime date;
  final double revenue;
  final double profit;
  final int salesCount;

  const DailyTrendPoint({
    required this.label,
    required this.date,
    required this.revenue,
    required this.profit,
    required this.salesCount,
  });
}

class DashboardSummary {
  final DashboardPeriod period;
  final double revenue;
  final double netProfit;
  final int salesCount;
  final double totalReceivables;
  final double totalPayables;
  final double totalCashAndBank;
  final List<DailyTrendPoint> trendPoints;
  final List<ProductModel> criticalProducts;
  final List<ContactModel> overdueContacts;

  const DashboardSummary({
    required this.period,
    required this.revenue,
    required this.netProfit,
    required this.salesCount,
    required this.totalReceivables,
    required this.totalPayables,
    required this.totalCashAndBank,
    required this.trendPoints,
    required this.criticalProducts,
    required this.overdueContacts,
  });
}

class SoldProductBreakdown {
  final int productId;
  final String productName;
  final String barcode;
  final String unit;
  final double quantitySold;
  final double revenue;
  final double cost;
  final double profit;

  const SoldProductBreakdown({
    required this.productId,
    required this.productName,
    required this.barcode,
    required this.unit,
    required this.quantitySold,
    required this.revenue,
    required this.cost,
    required this.profit,
  });

  double get marginPercent => revenue > 0 ? (profit / revenue) * 100.0 : 0.0;
}

class VatRateBreakdown {
  final double vatRate;
  final double salesBase;
  final double salesVat;
  final double purchaseBase;
  final double purchaseVat;

  const VatRateBreakdown({
    required this.vatRate,
    required this.salesBase,
    required this.salesVat,
    required this.purchaseBase,
    required this.purchaseVat,
  });

  double get netVatPayable => salesVat - purchaseVat;
}

class SalesReportSummary {
  final DateTime startDate;
  final DateTime endDate;
  final double totalRevenue; // Sales incl. or excl. VAT clearly tracked
  final double netSalesExclVat;
  final double totalCostOfGoods;
  final double grossProfit;
  final double operatingExpenses;
  final double otherIncome;
  final double netProfit;
  final double salesVatTotal;
  final double purchaseVatTotal;
  final int salesInvoiceCount;
  final int purchaseInvoiceCount;
  final int returnInvoiceCount;
  final List<SoldProductBreakdown> soldProducts;
  final List<VatRateBreakdown> vatBreakdowns;

  const SalesReportSummary({
    required this.startDate,
    required this.endDate,
    required this.totalRevenue,
    required this.netSalesExclVat,
    required this.totalCostOfGoods,
    required this.grossProfit,
    required this.operatingExpenses,
    required this.otherIncome,
    required this.netProfit,
    required this.salesVatTotal,
    required this.purchaseVatTotal,
    required this.salesInvoiceCount,
    required this.purchaseInvoiceCount,
    required this.returnInvoiceCount,
    required this.soldProducts,
    required this.vatBreakdowns,
  });

  double get profitMarginPercent =>
      netSalesExclVat > 0 ? (grossProfit / netSalesExclVat) * 100.0 : 0.0;

  double get netProfitMarginPercent =>
      netSalesExclVat > 0 ? (netProfit / netSalesExclVat) * 100.0 : 0.0;

  double get netVatBalance => salesVatTotal - purchaseVatTotal;
}

class SchemaForeignKeyInfo {
  final int id;
  final String fromColumn;
  final String toTable;
  final String toColumn;
  final String onUpdate;
  final String onDelete;

  const SchemaForeignKeyInfo({
    required this.id,
    required this.fromColumn,
    required this.toTable,
    required this.toColumn,
    required this.onUpdate,
    required this.onDelete,
  });
}

class SchemaColumnInfo {
  final int cid;
  final String name;
  final String type;
  final bool notNull;
  final String? defaultValue;
  final bool isPrimaryKey;
  final bool isForeignKey;
  final String? referencedTable;
  final String? referencedColumn;

  const SchemaColumnInfo({
    required this.cid,
    required this.name,
    required this.type,
    required this.notNull,
    this.defaultValue,
    required this.isPrimaryKey,
    this.isForeignKey = false,
    this.referencedTable,
    this.referencedColumn,
  });
}

class SchemaTableInfo {
  final String name;
  final String createSql;
  final int rowCount;
  final List<SchemaColumnInfo> columns;
  final List<SchemaForeignKeyInfo> foreignKeys;

  const SchemaTableInfo({
    required this.name,
    required this.createSql,
    required this.rowCount,
    required this.columns,
    required this.foreignKeys,
  });
}
