class InvoiceItemModel {
  final int? id;
  final int? invoiceId;
  final int productId;
  final String productName;
  final String barcode;
  final String unit;
  final double quantity;
  final double unitCost;
  final double unitPrice;
  final double discountAmount;
  final double vatRate;
  final double vatAmount;
  final double lineTotal;

  const InvoiceItemModel({
    this.id,
    this.invoiceId,
    required this.productId,
    required this.productName,
    required this.barcode,
    required this.unit,
    required this.quantity,
    required this.unitCost,
    required this.unitPrice,
    this.discountAmount = 0.0,
    required this.vatRate,
    required this.vatAmount,
    required this.lineTotal,
  });

  double get grossBeforeDiscount => quantity * unitPrice;

  double get netExclVat =>
      (grossBeforeDiscount - discountAmount).clamp(0.0, double.infinity);

  double get lineProfit => netExclVat - (quantity * unitCost);

  factory InvoiceItemModel.fromMap(Map<String, Object?> map) {
    return InvoiceItemModel(
      id: map['id'] as int?,
      invoiceId: map['invoice_id'] as int?,
      productId: (map['product_id'] as num).toInt(),
      productName: (map['product_name'] as String?) ?? '',
      barcode: (map['barcode'] as String?) ?? '',
      unit: (map['unit'] as String?) ?? 'Adet',
      quantity: ((map['quantity'] as num?) ?? 0).toDouble(),
      unitCost: ((map['unit_cost'] as num?) ?? 0).toDouble(),
      unitPrice: ((map['unit_price'] as num?) ?? 0).toDouble(),
      discountAmount: ((map['discount_amount'] as num?) ?? 0).toDouble(),
      vatRate: ((map['vat_rate'] as num?) ?? 20).toDouble(),
      vatAmount: ((map['vat_amount'] as num?) ?? 0).toDouble(),
      lineTotal: ((map['line_total'] as num?) ?? 0).toDouble(),
    );
  }

  Map<String, Object?> toMap() {
    return {
      if (id != null) 'id': id,
      if (invoiceId != null) 'invoice_id': invoiceId,
      'product_id': productId,
      'product_name': productName,
      'barcode': barcode,
      'unit': unit,
      'quantity': quantity,
      'unit_cost': unitCost,
      'unit_price': unitPrice,
      'discount_amount': discountAmount,
      'vat_rate': vatRate,
      'vat_amount': vatAmount,
      'line_total': lineTotal,
    };
  }
}

class InvoiceModel {
  final int? id;
  final String invoiceNo;
  final String type; // 'sale', 'purchase', 'return_sale'
  final int contactId;
  final String? contactName;
  final String? contactPhone;
  final String? contactTaxNo;
  final String? contactAddress;
  final double subtotal;
  final double discountTotal;
  final double vatTotal;
  final double grandTotal;
  final double paidAmount;
  final String paymentMethod; // 'cash', 'bank', 'credit', 'split'
  final DateTime? dueDate;
  final String notes;
  final String createdByRole; // 'admin' | 'staff'
  final DateTime createdAt;
  final List<InvoiceItemModel> items;

  const InvoiceModel({
    this.id,
    required this.invoiceNo,
    required this.type,
    required this.contactId,
    this.contactName,
    this.contactPhone,
    this.contactTaxNo,
    this.contactAddress,
    required this.subtotal,
    this.discountTotal = 0.0,
    required this.vatTotal,
    required this.grandTotal,
    required this.paidAmount,
    required this.paymentMethod,
    this.dueDate,
    this.notes = '',
    this.createdByRole = 'admin',
    required this.createdAt,
    this.items = const [],
  });

  double get remainingAmount =>
      (grandTotal - paidAmount).clamp(0.0, double.infinity);

  bool get isFullyPaid => remainingAmount <= 0.01;

  factory InvoiceModel.fromMap(
    Map<String, Object?> map, {
    List<InvoiceItemModel> items = const [],
  }) {
    final dueRaw = map['due_date'] as String?;
    return InvoiceModel(
      id: map['id'] as int?,
      invoiceNo: (map['invoice_no'] as String?) ?? '',
      type: (map['type'] as String?) ?? 'sale',
      contactId: (map['contact_id'] as num).toInt(),
      contactName: map['contact_name'] as String?,
      contactPhone: map['contact_phone'] as String?,
      contactTaxNo: map['contact_tax_no'] as String?,
      contactAddress: map['contact_address'] as String?,
      subtotal: ((map['subtotal'] as num?) ?? 0).toDouble(),
      discountTotal: ((map['discount_total'] as num?) ?? 0).toDouble(),
      vatTotal: ((map['vat_total'] as num?) ?? 0).toDouble(),
      grandTotal: ((map['grand_total'] as num?) ?? 0).toDouble(),
      paidAmount: ((map['paid_amount'] as num?) ?? 0).toDouble(),
      paymentMethod: (map['payment_method'] as String?) ?? 'cash',
      dueDate:
          (dueRaw != null && dueRaw.isNotEmpty) ? DateTime.tryParse(dueRaw) : null,
      notes: (map['notes'] as String?) ?? '',
      createdByRole: (map['created_by_role'] as String?) ?? 'admin',
      createdAt: DateTime.tryParse((map['created_at'] as String?) ?? '') ??
          DateTime.now(),
      items: items,
    );
  }

  Map<String, Object?> toMap() {
    return {
      if (id != null) 'id': id,
      'invoice_no': invoiceNo,
      'type': type,
      'contact_id': contactId,
      'subtotal': subtotal,
      'discount_total': discountTotal,
      'vat_total': vatTotal,
      'grand_total': grandTotal,
      'paid_amount': paidAmount,
      'payment_method': paymentMethod,
      'due_date': dueDate?.toIso8601String(),
      'notes': notes,
      'created_by_role': createdByRole,
      'created_at': createdAt.toIso8601String(),
    };
  }

  InvoiceModel copyWith({List<InvoiceItemModel>? items}) {
    return InvoiceModel(
      id: id,
      invoiceNo: invoiceNo,
      type: type,
      contactId: contactId,
      contactName: contactName,
      contactPhone: contactPhone,
      contactTaxNo: contactTaxNo,
      contactAddress: contactAddress,
      subtotal: subtotal,
      discountTotal: discountTotal,
      vatTotal: vatTotal,
      grandTotal: grandTotal,
      paidAmount: paidAmount,
      paymentMethod: paymentMethod,
      dueDate: dueDate,
      notes: notes,
      createdByRole: createdByRole,
      createdAt: createdAt,
      items: items ?? this.items,
    );
  }
}
