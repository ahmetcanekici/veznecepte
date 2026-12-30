class ProductModel {
  final int? id;
  final int? categoryId;
  final String? categoryName;
  final String? categoryColorHex;
  final String name;
  final String barcode;
  final String unit;
  final double purchasePrice;
  final double salePrice;
  final double vatRate;
  final double stockQuantity;
  final double criticalStock;
  final bool isActive;
  final DateTime createdAt;

  const ProductModel({
    this.id,
    this.categoryId,
    this.categoryName,
    this.categoryColorHex,
    required this.name,
    required this.barcode,
    required this.unit,
    required this.purchasePrice,
    required this.salePrice,
    required this.vatRate,
    required this.stockQuantity,
    required this.criticalStock,
    this.isActive = true,
    required this.createdAt,
  });

  bool get isCritical => stockQuantity <= criticalStock;

  double get unitProfit => salePrice - purchasePrice;

  double get profitMarginPercent =>
      salePrice > 0 ? ((salePrice - purchasePrice) / salePrice) * 100.0 : 0.0;

  double get salePriceWithVat => salePrice * (1.0 + vatRate / 100.0);

  double get stockCostValue => stockQuantity * purchasePrice;

  double get stockSaleValue => stockQuantity * salePrice;

  factory ProductModel.fromMap(Map<String, Object?> map) {
    return ProductModel(
      id: map['id'] as int?,
      categoryId: map['category_id'] as int?,
      categoryName: map['category_name'] as String?,
      categoryColorHex: map['category_color_hex'] as String?,
      name: (map['name'] as String?) ?? '',
      barcode: (map['barcode'] as String?) ?? '',
      unit: (map['unit'] as String?) ?? 'Adet',
      purchasePrice: ((map['purchase_price'] as num?) ?? 0).toDouble(),
      salePrice: ((map['sale_price'] as num?) ?? 0).toDouble(),
      vatRate: ((map['vat_rate'] as num?) ?? 20).toDouble(),
      stockQuantity: ((map['stock_quantity'] as num?) ?? 0).toDouble(),
      criticalStock: ((map['critical_stock'] as num?) ?? 5).toDouble(),
      isActive: ((map['is_active'] as int?) ?? 1) == 1,
      createdAt: DateTime.tryParse((map['created_at'] as String?) ?? '') ??
          DateTime.now(),
    );
  }

  Map<String, Object?> toMap() {
    return {
      if (id != null) 'id': id,
      'category_id': categoryId,
      'name': name,
      'barcode': barcode,
      'unit': unit,
      'purchase_price': purchasePrice,
      'sale_price': salePrice,
      'vat_rate': vatRate,
      'stock_quantity': stockQuantity,
      'critical_stock': criticalStock,
      'is_active': isActive ? 1 : 0,
      'created_at': createdAt.toIso8601String(),
    };
  }

  ProductModel copyWith({
    int? id,
    int? categoryId,
    String? categoryName,
    String? categoryColorHex,
    String? name,
    String? barcode,
    String? unit,
    double? purchasePrice,
    double? salePrice,
    double? vatRate,
    double? stockQuantity,
    double? criticalStock,
    bool? isActive,
    DateTime? createdAt,
  }) {
    return ProductModel(
      id: id ?? this.id,
      categoryId: categoryId ?? this.categoryId,
      categoryName: categoryName ?? this.categoryName,
      categoryColorHex: categoryColorHex ?? this.categoryColorHex,
      name: name ?? this.name,
      barcode: barcode ?? this.barcode,
      unit: unit ?? this.unit,
      purchasePrice: purchasePrice ?? this.purchasePrice,
      salePrice: salePrice ?? this.salePrice,
      vatRate: vatRate ?? this.vatRate,
      stockQuantity: stockQuantity ?? this.stockQuantity,
      criticalStock: criticalStock ?? this.criticalStock,
      isActive: isActive ?? this.isActive,
      createdAt: createdAt ?? this.createdAt,
    );
  }
}

class StockMovementModel {
  final int? id;
  final int productId;
  final String? productName;
  final String? productUnit;
  final int? invoiceId;
  final String type; // 'in', 'sale', 'return', 'count'
  final double quantityChange;
  final double previousStock;
  final double newStock;
  final String note;
  final DateTime createdAt;

  const StockMovementModel({
    this.id,
    required this.productId,
    this.productName,
    this.productUnit,
    this.invoiceId,
    required this.type,
    required this.quantityChange,
    required this.previousStock,
    required this.newStock,
    required this.note,
    required this.createdAt,
  });

  factory StockMovementModel.fromMap(Map<String, Object?> map) {
    return StockMovementModel(
      id: map['id'] as int?,
      productId: (map['product_id'] as num).toInt(),
      productName: map['product_name'] as String?,
      productUnit: map['product_unit'] as String?,
      invoiceId: map['invoice_id'] as int?,
      type: (map['type'] as String?) ?? 'in',
      quantityChange: ((map['quantity_change'] as num?) ?? 0).toDouble(),
      previousStock: ((map['previous_stock'] as num?) ?? 0).toDouble(),
      newStock: ((map['new_stock'] as num?) ?? 0).toDouble(),
      note: (map['note'] as String?) ?? '',
      createdAt: DateTime.tryParse((map['created_at'] as String?) ?? '') ??
          DateTime.now(),
    );
  }

  Map<String, Object?> toMap() {
    return {
      if (id != null) 'id': id,
      'product_id': productId,
      'invoice_id': invoiceId,
      'type': type,
      'quantity_change': quantityChange,
      'previous_stock': previousStock,
      'new_stock': newStock,
      'note': note,
      'created_at': createdAt.toIso8601String(),
    };
  }
}
