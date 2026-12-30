import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sqflite/sqflite.dart';

import '../../core/providers/app_settings_provider.dart';
import '../../core/security/security_service.dart';
import '../local/app_database.dart';
import '../models/account_model.dart';
import '../models/category_model.dart';
import '../models/check_model.dart';
import '../models/contact_model.dart';
import '../models/invoice_model.dart';
import '../models/product_model.dart';
import '../models/report_models.dart';
import '../models/sms_log_model.dart';

/// Incremented after every database mutation so reactive FutureProviders rebuild immediately.
class DatabaseRevisionNotifier extends Notifier<int> {
  @override
  int build() => 0;

  void bump() => state = state + 1;
}

final dbRevisionProvider = NotifierProvider<DatabaseRevisionNotifier, int>(
  DatabaseRevisionNotifier.new,
);

final erpRepositoryProvider = Provider<ErpRepository>((ref) {
  return ErpRepository(ref);
});

class CartDraftLine {
  final ProductModel product;
  final double quantity;
  final double unitPrice;
  final double lineDiscount;

  const CartDraftLine({
    required this.product,
    required this.quantity,
    required this.unitPrice,
    this.lineDiscount = 0.0,
  });

  CartDraftLine copyWith({
    ProductModel? product,
    double? quantity,
    double? unitPrice,
    double? lineDiscount,
  }) {
    return CartDraftLine(
      product: product ?? this.product,
      quantity: quantity ?? this.quantity,
      unitPrice: unitPrice ?? this.unitPrice,
      lineDiscount: lineDiscount ?? this.lineDiscount,
    );
  }

  double get grossTotal => quantity * unitPrice;

  double get netExclVat =>
      (grossTotal - lineDiscount).clamp(0.0, double.infinity);

  double get vatAmount => netExclVat * (product.vatRate / 100.0);

  double get lineTotalInclVat => netExclVat + vatAmount;
}

class ErpRepository {
  final Ref _ref;
  ErpRepository(this._ref);

  Future<Database> get _db => AppDatabase.instance.database;

  void _notifyChanged() {
    _ref.read(dbRevisionProvider.notifier).bump();
  }

  double _r2(double v) {
    if (v.isNaN || v.isInfinite) return 0.0;
    return (v * 100.0).roundToDouble() / 100.0;
  }

  void _requireAdmin(String operation) {
    final role = _ref.read(appSettingsProvider).activeRole;
    if (!role.isAdmin) {
      throw StateError('UNAUTHORIZED_ROLE:$operation');
    }
  }

  // ---------------------------------------------------------------------------
  // DEMO DATA RESET, WIPE & JSON BACKUP
  // ---------------------------------------------------------------------------
  Future<void> resetDemoData() async {
    _requireAdmin('resetDemoData');
    await AppDatabase.instance.resetAndReseedDemoData();
    _notifyChanged();
  }

  Future<void> wipeAllUserData() async {
    _requireAdmin('wipeAllUserData');
    await AppDatabase.instance.wipeAllDataForFreshStart();
    _notifyChanged();
  }

  Future<Map<String, Object?>> exportDatabaseBackupMap() async {
    _requireAdmin('exportDatabaseBackupMap');
    final db = await _db;
    const tables = [
      'categories',
      'products',
      'contacts',
      'accounts',
      'invoices',
      'invoice_items',
      'stock_movements',
      'contact_transactions',
      'account_transactions',
      'checks_notes',
      'sms_logs',
    ];
    final data = <String, Object?>{
      'app': 'VezneCepte ERP',
      'schema_version': 1,
      'exported_at': DateTime.now().toIso8601String(),
    };
    for (final t in tables) {
      data[t] = await db.query(t);
    }
    return data;
  }

  // ---------------------------------------------------------------------------
  // CATEGORIES & PRODUCTS
  // ---------------------------------------------------------------------------
  Future<List<CategoryModel>> getCategories() async {
    final db = await _db;
    final rows = await db.query('categories', orderBy: 'name ASC');
    return rows.map(CategoryModel.fromMap).toList();
  }

  Future<int> createCategory(String name, String colorHex) async {
    final db = await _db;
    final id = await db.insert('categories', {
      'name': name.trim(),
      'color_hex': colorHex,
      'created_at': DateTime.now().toIso8601String(),
    });
    _notifyChanged();
    return id;
  }

  Future<List<ProductModel>> getProducts({
    String search = '',
    int? categoryId,
    bool criticalOnly = false,
  }) async {
    final db = await _db;
    final where = <String>['p.is_active = 1'];
    final args = <Object?>[];

    if (search.trim().isNotEmpty) {
      where.add('(LOWER(p.name) LIKE ? OR p.barcode LIKE ?)');
      final q = '%${search.trim().toLowerCase()}%';
      args.addAll([q, '%${search.trim()}%']);
    }
    if (categoryId != null) {
      where.add('p.category_id = ?');
      args.add(categoryId);
    }
    if (criticalOnly) {
      where.add('p.stock_quantity <= p.critical_stock');
    }

    final rows = await db.rawQuery('''
      SELECT p.*, c.name AS category_name, c.color_hex AS category_color_hex
      FROM products p
      LEFT JOIN categories c ON c.id = p.category_id
      WHERE ${where.join(' AND ')}
      ORDER BY p.name ASC
    ''', args);

    return rows.map(ProductModel.fromMap).toList();
  }

  Future<int> getActiveProductCount() async {
    final db = await _db;
    final res = await db.rawQuery(
      'SELECT COUNT(*) AS cnt FROM products WHERE is_active = 1',
    );
    return ((res.first['cnt'] as num?) ?? 0).toInt();
  }

  Future<ProductModel?> getProductByBarcode(String barcode) async {
    final db = await _db;
    final rows = await db.rawQuery('''
      SELECT p.*, c.name AS category_name, c.color_hex AS category_color_hex
      FROM products p
      LEFT JOIN categories c ON c.id = p.category_id
      WHERE p.barcode = ? AND p.is_active = 1
      LIMIT 1
    ''', [barcode.trim()]);
    if (rows.isEmpty) return null;
    return ProductModel.fromMap(rows.first);
  }

  Future<ProductModel?> getProductById(int id) async {
    final db = await _db;
    final rows = await db.rawQuery('''
      SELECT p.*, c.name AS category_name, c.color_hex AS category_color_hex
      FROM products p
      LEFT JOIN categories c ON c.id = p.category_id
      WHERE p.id = ?
      LIMIT 1
    ''', [id]);
    if (rows.isEmpty) return null;
    return ProductModel.fromMap(rows.first);
  }

  Future<int> saveProduct(ProductModel product) async {
    final db = await _db;
    int resultId = 0;

    await db.transaction((txn) async {
      final dup = await txn.query(
        'products',
        where: product.id == null ? 'barcode = ?' : 'barcode = ? AND id != ?',
        whereArgs: product.id == null
            ? [product.barcode.trim()]
            : [product.barcode.trim(), product.id],
      );
      if (dup.isNotEmpty) {
        throw StateError('BARCODE_EXISTS');
      }

      if (product.id == null) {
        resultId = await txn.insert('products', product.toMap());
        if (product.stockQuantity > 0) {
          await txn.insert('stock_movements', {
            'product_id': resultId,
            'invoice_id': null,
            'type': 'in',
            'quantity_change': product.stockQuantity,
            'previous_stock': 0.0,
            'new_stock': product.stockQuantity,
            'note': 'İlk Stok Tanımı',
            'created_at': DateTime.now().toIso8601String(),
          });
        }
      } else {
        resultId = product.id!;
        final existingRows = await txn.query(
          'products',
          where: 'id = ?',
          whereArgs: [resultId],
        );
        final prevStock = existingRows.isNotEmpty
            ? ((existingRows.first['stock_quantity'] as num?) ?? 0).toDouble()
            : product.stockQuantity;
        await txn.update(
          'products',
          product.toMap(),
          where: 'id = ?',
          whereArgs: [resultId],
        );
        if ((product.stockQuantity - prevStock).abs() > 0.001) {
          await txn.insert('stock_movements', {
            'product_id': resultId,
            'invoice_id': null,
            'type': 'count',
            'quantity_change': _r2(product.stockQuantity - prevStock),
            'previous_stock': prevStock,
            'new_stock': product.stockQuantity,
            'note': 'Kart Düzenleme / Sayım Güncellemesi',
            'created_at': DateTime.now().toIso8601String(),
          });
        }
      }
    });

    _notifyChanged();
    return resultId;
  }

  Future<void> deleteProduct(int productId) async {
    _requireAdmin('deleteProduct');
    final db = await _db;
    final used = await db.query(
      'invoice_items',
      where: 'product_id = ?',
      whereArgs: [productId],
      limit: 1,
    );
    if (used.isNotEmpty) {
      // Soft-archive if referenced by historical invoices so FK RESTRICT integrity holds
      await db.update(
        'products',
        {'is_active': 0},
        where: 'id = ?',
        whereArgs: [productId],
      );
    } else {
      await db.delete('products', where: 'id = ?', whereArgs: [productId]);
    }
    _notifyChanged();
  }

  Future<void> adjustStockTransaction({
    required int productId,
    required String movementType, // 'in' | 'count' | 'return'
    required double quantityOrTarget,
    required String note,
  }) async {
    final db = await _db;
    await db.transaction((txn) async {
      final rows = await txn.query(
        'products',
        where: 'id = ?',
        whereArgs: [productId],
        limit: 1,
      );
      if (rows.isEmpty) throw StateError('PRODUCT_NOT_FOUND');

      final prev = ((rows.first['stock_quantity'] as num?) ?? 0).toDouble();
      final double newStock;
      final double delta;

      if (movementType == 'count') {
        newStock = _r2(quantityOrTarget.clamp(0.0, double.infinity));
        delta = _r2(newStock - prev);
      } else {
        delta = _r2(quantityOrTarget);
        newStock = _r2((prev + delta).clamp(0.0, double.infinity));
      }

      await txn.update(
        'products',
        {'stock_quantity': newStock},
        where: 'id = ?',
        whereArgs: [productId],
      );

      await txn.insert('stock_movements', {
        'product_id': productId,
        'invoice_id': null,
        'type': movementType,
        'quantity_change': delta,
        'previous_stock': prev,
        'new_stock': newStock,
        'note': note.trim().isEmpty ? 'Stok Hareketi' : note.trim(),
        'created_at': DateTime.now().toIso8601String(),
      });
    });
    _notifyChanged();
  }

  Future<List<StockMovementModel>> getStockMovements({int? productId}) async {
    final db = await _db;
    final rows = await db.rawQuery('''
      SELECT sm.*, p.name AS product_name, p.unit AS product_unit
      FROM stock_movements sm
      INNER JOIN products p ON p.id = sm.product_id
      ${productId != null ? 'WHERE sm.product_id = ?' : ''}
      ORDER BY sm.created_at DESC, sm.id DESC
      LIMIT 150
    ''', productId != null ? [productId] : []);
    return rows.map(StockMovementModel.fromMap).toList();
  }

  // ---------------------------------------------------------------------------
  // CONTACTS (MÜŞTERİ & TEDARİKÇİ)
  // ---------------------------------------------------------------------------
  Future<List<ContactModel>> getContacts({
    String search = '',
    String filter = 'all', // 'all', 'customer', 'supplier', 'receivable', 'overdue'
  }) async {
    final db = await _db;
    final where = <String>['1 = 1'];
    final args = <Object?>[];

    if (search.trim().isNotEmpty) {
      final q = '%${search.trim().toLowerCase()}%';
      where.add(
        '(LOWER(name) LIKE ? OR phone LIKE ? OR tax_no LIKE ?)',
      );
      args.addAll([q, '%${search.trim()}%', '%${search.trim()}%']);
    }

    if (filter == 'customer') {
      where.add("(type = 'customer' OR type = 'both')");
    } else if (filter == 'supplier') {
      where.add("(type = 'supplier' OR type = 'both')");
    } else if (filter == 'receivable') {
      where.add('balance > 0.01');
    }

    final rows = await db.query(
      'contacts',
      where: where.join(' AND '),
      whereArgs: args,
      orderBy: 'is_walk_in DESC, name ASC',
    );
    var list = rows.map(ContactModel.fromMap).toList();
    if (filter == 'overdue') {
      list = list.where((c) => c.isOverdue).toList();
    }
    return list;
  }

  Future<int> getNonWalkInContactCount() async {
    final db = await _db;
    final res = await db.rawQuery(
      'SELECT COUNT(*) AS cnt FROM contacts WHERE is_walk_in = 0',
    );
    return ((res.first['cnt'] as num?) ?? 0).toInt();
  }

  Future<ContactModel?> getContactById(int id) async {
    final db = await _db;
    final rows = await db.query('contacts', where: 'id = ?', whereArgs: [id]);
    if (rows.isEmpty) return null;
    return ContactModel.fromMap(rows.first);
  }

  Future<ContactModel> getDefaultWalkInCustomer() async {
    final db = await _db;
    final rows = await db.query(
      'contacts',
      where: 'is_walk_in = 1',
      limit: 1,
    );
    if (rows.isNotEmpty) return ContactModel.fromMap(rows.first);
    final all = await getContacts(filter: 'customer');
    return all.first;
  }

  Future<int> saveContact(ContactModel contact) async {
    final db = await _db;
    int id;
    if (contact.id == null) {
      id = await db.insert('contacts', contact.toMap());
    } else {
      id = contact.id!;
      await db.update(
        'contacts',
        contact.toMap(),
        where: 'id = ?',
        whereArgs: [id],
      );
    }
    _notifyChanged();
    return id;
  }

  Future<void> deleteContact(int contactId) async {
    _requireAdmin('deleteContact');
    final db = await _db;
    final contact = await getContactById(contactId);
    if (contact != null && contact.isWalkIn) {
      throw StateError('CANNOT_DELETE_WALK_IN');
    }
    final invCount = await db.query(
      'invoices',
      where: 'contact_id = ?',
      whereArgs: [contactId],
      limit: 1,
    );
    final chkCount = await db.query(
      'checks_notes',
      where: 'contact_id = ?',
      whereArgs: [contactId],
      limit: 1,
    );
    if (invCount.isNotEmpty || chkCount.isNotEmpty) {
      throw StateError('CONTACT_HAS_RECORDS');
    }
    await db.delete('contacts', where: 'id = ?', whereArgs: [contactId]);
    _notifyChanged();
  }

  Future<List<ContactTransactionModel>> getContactTransactions(
    int contactId,
  ) async {
    final db = await _db;
    final rows = await db.rawQuery('''
      SELECT ct.*, a.name AS account_name
      FROM contact_transactions ct
      LEFT JOIN accounts a ON a.id = ct.account_id
      WHERE ct.contact_id = ?
      ORDER BY ct.created_at DESC, ct.id DESC
    ''', [contactId]);
    return rows.map(ContactTransactionModel.fromMap).toList();
  }

  /// Atomic Collection (Tahsilat from Customer) or Payment (Ödeme to Supplier)
  Future<void> recordContactCollectionOrPaymentTransaction({
    required int contactId,
    required int accountId,
    required bool isCollection, // true: customer pays us; false: we pay supplier
    required double amount,
    required String description,
  }) async {
    final db = await _db;
    final cleanAmount = SecurityService.sanitizePositiveAmount(amount);
    if (cleanAmount <= 0) return;

    await db.transaction((txn) async {
      final cRows = await txn.query(
        'contacts',
        where: 'id = ?',
        whereArgs: [contactId],
        limit: 1,
      );
      final aRows = await txn.query(
        'accounts',
        where: 'id = ?',
        whereArgs: [accountId],
        limit: 1,
      );
      if (cRows.isEmpty || aRows.isEmpty) {
        throw StateError('ENTITY_NOT_FOUND');
      }

      final contactName = (cRows.first['name'] as String?) ?? '';
      final prevContactBal = ((cRows.first['balance'] as num?) ?? 0).toDouble();
      final prevAccBal = ((aRows.first['balance'] as num?) ?? 0).toDouble();

      // Collection reduces customer's positive balance; Payment reduces supplier's negative balance (moves toward 0)
      final newContactBal = _r2(
        prevContactBal + (isCollection ? -cleanAmount : cleanAmount),
      );
      final newAccBal = _r2(
        prevAccBal + (isCollection ? cleanAmount : -cleanAmount),
      );

      final updateMap = <String, Object?>{'balance': newContactBal};
      if (newContactBal <= 0.01) {
        updateMap['oldest_unpaid_due_date'] = null;
      }

      await txn.update(
        'contacts',
        updateMap,
        where: 'id = ?',
        whereArgs: [contactId],
      );
      await txn.update(
        'accounts',
        {'balance': newAccBal},
        where: 'id = ?',
        whereArgs: [accountId],
      );

      final nowIso = DateTime.now().toIso8601String();
      final desc = description.trim().isEmpty
          ? (isCollection ? 'Cari Tahsilat' : 'Tedarikçi Ödemesi')
          : description.trim();

      await txn.insert('contact_transactions', {
        'contact_id': contactId,
        'invoice_id': null,
        'account_id': accountId,
        'type': isCollection ? 'collection' : 'payment',
        'amount': cleanAmount,
        'balance_after': newContactBal,
        'due_date': null,
        'description': desc,
        'created_at': nowIso,
      });

      await txn.insert('account_transactions', {
        'account_id': accountId,
        'related_account_id': null,
        'invoice_id': null,
        'contact_id': contactId,
        'type': isCollection ? 'collection' : 'payment',
        'direction': isCollection ? 'in' : 'out',
        'category': isCollection ? 'Cari Tahsilat' : 'Cari Ödeme',
        'amount': cleanAmount,
        'description': '$contactName - $desc',
        'created_at': nowIso,
      });
    });

    _notifyChanged();
  }

  // ---------------------------------------------------------------------------
  // ATOMIC POS SALE / PURCHASE / RETURN INVOICE TRANSACTION
  // ---------------------------------------------------------------------------
  Future<InvoiceModel> createInvoiceTransaction({
    required String type, // 'sale' | 'purchase' | 'return_sale'
    required int contactId,
    required List<CartDraftLine> lines,
    double globalDiscount = 0.0,
    required String paymentMethod, // 'cash' | 'bank' | 'credit' | 'split'
    int? cashAccountId,
    int? bankAccountId,
    double splitCashAmount = 0.0,
    double splitBankAmount = 0.0,
    DateTime? dueDate,
    String notes = '',
    String createdByRole = 'admin',
  }) async {
    if (lines.isEmpty) {
      throw StateError('EMPTY_CART');
    }

    final db = await _db;
    late InvoiceModel createdInvoice;

    await db.transaction((txn) async {
      final now = DateTime.now();
      final nowIso = now.toIso8601String();

      final cRows = await txn.query(
        'contacts',
        where: 'id = ?',
        whereArgs: [contactId],
        limit: 1,
      );
      if (cRows.isEmpty) throw StateError('CONTACT_NOT_FOUND');
      final contact = ContactModel.fromMap(cRows.first);

      // Compute raw totals and distribute globalDiscount proportionally across lines
      double rawNetSum = 0.0;
      for (final l in lines) {
        rawNetSum += l.netExclVat;
      }
      final effectiveGlobalDisc = _r2(globalDiscount.clamp(0.0, rawNetSum));

      double subtotal = 0.0;
      double totalDiscount = 0.0;
      double vatTotal = 0.0;
      double grandTotal = 0.0;

      final preparedItems = <InvoiceItemModel>[];

      for (final line in lines) {
        final pRows = await txn.query(
          'products',
          where: 'id = ?',
          whereArgs: [line.product.id],
          limit: 1,
        );
        if (pRows.isEmpty) throw StateError('PRODUCT_NOT_FOUND');
        final currentProd = ProductModel.fromMap(pRows.first);

        // Validate stock for sales
        if (type == 'sale' && currentProd.stockQuantity < line.quantity) {
          throw StateError('INSUFFICIENT_STOCK:${currentProd.name}');
        }

        final shareOfGlobal = rawNetSum > 0
            ? _r2(effectiveGlobalDisc * (line.netExclVat / rawNetSum))
            : 0.0;
        final gross = _r2(line.quantity * line.unitPrice);
        final combinedDisc = _r2(
          (line.lineDiscount + shareOfGlobal).clamp(0.0, gross),
        );
        final net = _r2(gross - combinedDisc);
        final vat = _r2(net * (currentProd.vatRate / 100.0));
        final lineTotal = _r2(net + vat);

        subtotal = _r2(subtotal + gross);
        totalDiscount = _r2(totalDiscount + combinedDisc);
        vatTotal = _r2(vatTotal + vat);
        grandTotal = _r2(grandTotal + lineTotal);

        final unitCostForRecord =
            type == 'purchase' ? line.unitPrice : currentProd.purchasePrice;

        preparedItems.add(
          InvoiceItemModel(
            productId: currentProd.id!,
            productName: currentProd.name,
            barcode: currentProd.barcode,
            unit: currentProd.unit,
            quantity: line.quantity,
            unitCost: unitCostForRecord,
            unitPrice: line.unitPrice,
            discountAmount: combinedDisc,
            vatRate: currentProd.vatRate,
            vatAmount: vat,
            lineTotal: lineTotal,
          ),
        );
      }

      // Resolve paid cash/bank/credit amounts
      double cashPart = 0.0;
      double bankPart = 0.0;
      if (paymentMethod == 'cash') {
        cashPart = grandTotal;
      } else if (paymentMethod == 'bank') {
        bankPart = grandTotal;
      } else if (paymentMethod == 'credit') {
        cashPart = 0.0;
        bankPart = 0.0;
      } else if (paymentMethod == 'split') {
        cashPart = _r2(splitCashAmount.clamp(0.0, grandTotal));
        bankPart = _r2(
          splitBankAmount.clamp(0.0, (grandTotal - cashPart).clamp(0.0, grandTotal)),
        );
      }

      final paidAmount = _r2(cashPart + bankPart);
      final unpaidCreditPart = _r2(
        (grandTotal - paidAmount).clamp(0.0, double.infinity),
      );

      if (unpaidCreditPart > 0.01 && contact.isWalkIn) {
        throw StateError('WALK_IN_CANNOT_USE_CREDIT');
      }

      // Generate unique sequential invoice_no
      final countRes = await txn.rawQuery('SELECT COUNT(*) AS cnt FROM invoices');
      final seq = (((countRes.first['cnt'] as num?) ?? 0).toInt()) + 1001;
      final prefix = switch (type) {
        'purchase' => 'ALS',
        'return_sale' => 'IAD',
        _ => 'SAT',
      };
      final invoiceNo =
          '$prefix-${now.year}-${seq}_${now.millisecond.toString().padLeft(3, '0')}';

      final resolvedDueDate = unpaidCreditPart > 0.01
          ? (dueDate ??
              now.add(
                Duration(
                  days: contact.paymentTermDays > 0
                      ? contact.paymentTermDays
                      : 15,
                ),
              ))
          : null;

      final invoiceId = await txn.insert('invoices', {
        'invoice_no': invoiceNo,
        'type': type,
        'contact_id': contactId,
        'subtotal': subtotal,
        'discount_total': totalDiscount,
        'vat_total': vatTotal,
        'grand_total': grandTotal,
        'paid_amount': paidAmount,
        'payment_method': paymentMethod,
        'due_date': resolvedDueDate?.toIso8601String(),
        'notes': notes.trim(),
        'created_by_role': createdByRole,
        'created_at': nowIso,
      });

      // Insert items + update product stocks + log stock movements
      final savedItems = <InvoiceItemModel>[];
      for (final item in preparedItems) {
        final itemMap = item.toMap()..['invoice_id'] = invoiceId;
        final itemId = await txn.insert('invoice_items', itemMap);
        savedItems.add(
          InvoiceItemModel(
            id: itemId,
            invoiceId: invoiceId,
            productId: item.productId,
            productName: item.productName,
            barcode: item.barcode,
            unit: item.unit,
            quantity: item.quantity,
            unitCost: item.unitCost,
            unitPrice: item.unitPrice,
            discountAmount: item.discountAmount,
            vatRate: item.vatRate,
            vatAmount: item.vatAmount,
            lineTotal: item.lineTotal,
          ),
        );

        final pRows = await txn.query(
          'products',
          where: 'id = ?',
          whereArgs: [item.productId],
          limit: 1,
        );
        final prevStock =
            ((pRows.first['stock_quantity'] as num?) ?? 0).toDouble();
        final stockDelta =
            type == 'sale' ? -item.quantity : item.quantity; // purchase & return_sale add stock
        final newStock = _r2(prevStock + stockDelta);

        final prodUpdate = <String, Object?>{'stock_quantity': newStock};
        if (type == 'purchase' && item.unitPrice > 0) {
          prodUpdate['purchase_price'] = item.unitPrice;
        }
        await txn.update(
          'products',
          prodUpdate,
          where: 'id = ?',
          whereArgs: [item.productId],
        );

        final movType = switch (type) {
          'purchase' => 'in',
          'return_sale' => 'return',
          _ => 'sale',
        };
        await txn.insert('stock_movements', {
          'product_id': item.productId,
          'invoice_id': invoiceId,
          'type': movType,
          'quantity_change': _r2(stockDelta),
          'previous_stock': prevStock,
          'new_stock': newStock,
          'note': '$invoiceNo (${contact.name})',
          'created_at': nowIso,
        });
      }

      // Money movement direction: sale -> inflow ('in'), purchase & return_sale -> outflow ('out')
      final isMoneyInflow = type == 'sale';

      Future<void> applyAccountPart(int accId, double partAmount) async {
        if (partAmount <= 0.009) return;
        final aRows = await txn.query(
          'accounts',
          where: 'id = ?',
          whereArgs: [accId],
          limit: 1,
        );
        if (aRows.isEmpty) throw StateError('ACCOUNT_NOT_FOUND');
        final prevBal = ((aRows.first['balance'] as num?) ?? 0).toDouble();
        final nextBal = _r2(
          prevBal + (isMoneyInflow ? partAmount : -partAmount),
        );
        await txn.update(
          'accounts',
          {'balance': nextBal},
          where: 'id = ?',
          whereArgs: [accId],
        );
        await txn.insert('account_transactions', {
          'account_id': accId,
          'related_account_id': null,
          'invoice_id': invoiceId,
          'contact_id': contactId,
          'type': type == 'purchase' ? 'purchase' : 'sale',
          'direction': isMoneyInflow ? 'in' : 'out',
          'category': switch (type) {
            'purchase' => 'Mal Alımı',
            'return_sale' => 'Satış İadesi',
            _ => 'Satış Tahsilatı',
          },
          'amount': partAmount,
          'description': '$invoiceNo (${contact.name})',
          'created_at': nowIso,
        });
      }

      if (cashPart > 0.009) {
        final targetCashId =
            cashAccountId ?? await _findDefaultAccountId(txn, 'cash');
        await applyAccountPart(targetCashId, cashPart);
      }
      if (bankPart > 0.009) {
        final targetBankId =
            bankAccountId ?? await _findDefaultAccountId(txn, 'bank');
        await applyAccountPart(targetBankId, bankPart);
      }

      // Update Contact Ledger if there is an unpaid credit portion
      if (unpaidCreditPart > 0.009) {
        // sale increases contact receivable (+), purchase & return_sale decrease balance (-)
        final contactDelta =
            type == 'sale' ? unpaidCreditPart : -unpaidCreditPart;
        final newContactBal = _r2(contact.balance + contactDelta);

        DateTime? nextOldestDue = contact.oldestUnpaidDueDate;
        if (newContactBal > 0.01) {
          if (nextOldestDue == null ||
              (resolvedDueDate != null &&
                  resolvedDueDate.isBefore(nextOldestDue))) {
            nextOldestDue = resolvedDueDate;
          }
        } else {
          nextOldestDue = null;
        }

        await txn.update(
          'contacts',
          {
            'balance': newContactBal,
            'oldest_unpaid_due_date': nextOldestDue?.toIso8601String(),
          },
          where: 'id = ?',
          whereArgs: [contactId],
        );

        await txn.insert('contact_transactions', {
          'contact_id': contactId,
          'invoice_id': invoiceId,
          'account_id': null,
          'type': type == 'sale' ? 'debit' : 'credit',
          'amount': unpaidCreditPart,
          'balance_after': newContactBal,
          'due_date': resolvedDueDate?.toIso8601String(),
          'description': '$invoiceNo Açık Hesap Bakiyesi',
          'created_at': nowIso,
        });
      }

      createdInvoice = InvoiceModel(
        id: invoiceId,
        invoiceNo: invoiceNo,
        type: type,
        contactId: contactId,
        contactName: contact.name,
        contactPhone: contact.phone,
        contactTaxNo: contact.taxNo,
        contactAddress: contact.address,
        subtotal: subtotal,
        discountTotal: totalDiscount,
        vatTotal: vatTotal,
        grandTotal: grandTotal,
        paidAmount: paidAmount,
        paymentMethod: paymentMethod,
        dueDate: resolvedDueDate,
        notes: notes.trim(),
        createdByRole: createdByRole,
        createdAt: now,
        items: savedItems,
      );
    });

    _notifyChanged();
    return createdInvoice;
  }

  Future<int> _findDefaultAccountId(
    DatabaseExecutor txn,
    String accType,
  ) async {
    final rows = await txn.query(
      'accounts',
      where: 'type = ?',
      whereArgs: [accType],
      orderBy: 'is_default DESC, id ASC',
      limit: 1,
    );
    if (rows.isNotEmpty) return (rows.first['id'] as num).toInt();
    final anyRows = await txn.query('accounts', limit: 1);
    if (anyRows.isNotEmpty) return (anyRows.first['id'] as num).toInt();
    throw StateError('NO_ACCOUNT_AVAILABLE');
  }

  // ---------------------------------------------------------------------------
  // INVOICES QUERIES
  // ---------------------------------------------------------------------------
  Future<List<InvoiceModel>> getInvoices({
    String search = '',
    String typeFilter = 'all', // 'all', 'sale', 'purchase', 'return_sale'
    DateTime? startDate,
    DateTime? endDate,
    String? createdByRole,
  }) async {
    final db = await _db;
    final where = <String>['1 = 1'];
    final args = <Object?>[];

    if (typeFilter != 'all') {
      where.add('i.type = ?');
      args.add(typeFilter);
    }
    if (search.trim().isNotEmpty) {
      final q = '%${search.trim().toLowerCase()}%';
      where.add('(LOWER(i.invoice_no) LIKE ? OR LOWER(c.name) LIKE ?)');
      args.addAll([q, q]);
    }
    if (startDate != null) {
      final start = DateTime(startDate.year, startDate.month, startDate.day);
      where.add('i.created_at >= ?');
      args.add(start.toIso8601String());
    }
    if (endDate != null) {
      final end = DateTime(
        endDate.year,
        endDate.month,
        endDate.day,
        23,
        59,
        59,
      );
      where.add('i.created_at <= ?');
      args.add(end.toIso8601String());
    }
    if (createdByRole != null) {
      where.add('i.created_by_role = ?');
      args.add(createdByRole);
    }

    final rows = await db.rawQuery('''
      SELECT i.*, c.name AS contact_name, c.phone AS contact_phone,
             c.tax_no AS contact_tax_no, c.address AS contact_address
      FROM invoices i
      INNER JOIN contacts c ON c.id = i.contact_id
      WHERE ${where.join(' AND ')}
      ORDER BY i.created_at DESC, i.id DESC
    ''', args);

    return rows.map((r) => InvoiceModel.fromMap(r)).toList();
  }

  Future<InvoiceModel?> getInvoiceDetail(int invoiceId) async {
    final db = await _db;
    final rows = await db.rawQuery('''
      SELECT i.*, c.name AS contact_name, c.phone AS contact_phone,
             c.tax_no AS contact_tax_no, c.address AS contact_address
      FROM invoices i
      INNER JOIN contacts c ON c.id = i.contact_id
      WHERE i.id = ?
      LIMIT 1
    ''', [invoiceId]);
    if (rows.isEmpty) return null;

    final itemRows = await db.query(
      'invoice_items',
      where: 'invoice_id = ?',
      whereArgs: [invoiceId],
      orderBy: 'id ASC',
    );
    final items = itemRows.map(InvoiceItemModel.fromMap).toList();
    return InvoiceModel.fromMap(rows.first, items: items);
  }

  // ---------------------------------------------------------------------------
  // CASH & BANK ACCOUNTS + INCOME/EXPENSE + VIRMAN (TRANSFER)
  // ---------------------------------------------------------------------------
  Future<List<AccountModel>> getAccounts({String? type}) async {
    final db = await _db;
    final rows = await db.query(
      'accounts',
      where: type != null ? 'type = ?' : null,
      whereArgs: type != null ? [type] : null,
      orderBy: 'type ASC, is_default DESC, id ASC',
    );
    return rows.map(AccountModel.fromMap).toList();
  }

  Future<int> saveAccount(AccountModel account) async {
    final db = await _db;
    int id;
    if (account.id == null) {
      id = await db.insert('accounts', account.toMap());
      if (account.balance != 0) {
        await db.insert('account_transactions', {
          'account_id': id,
          'type': account.balance > 0 ? 'income' : 'expense',
          'direction': account.balance >= 0 ? 'in' : 'out',
          'category': 'Açılış Bakiyesi',
          'amount': account.balance.abs(),
          'description': '${account.name} Açılış Devir Bakiyesi',
          'created_at': DateTime.now().toIso8601String(),
        });
      }
    } else {
      id = account.id!;
      await db.update(
        'accounts',
        account.toMap(),
        where: 'id = ?',
        whereArgs: [id],
      );
    }
    _notifyChanged();
    return id;
  }

  Future<void> recordIncomeOrExpenseTransaction({
    required int accountId,
    required bool isIncome,
    required String category,
    required double amount,
    required String description,
  }) async {
    final db = await _db;
    final cleanAmount = SecurityService.sanitizePositiveAmount(amount);
    if (cleanAmount <= 0) return;

    await db.transaction((txn) async {
      final rows = await txn.query(
        'accounts',
        where: 'id = ?',
        whereArgs: [accountId],
        limit: 1,
      );
      if (rows.isEmpty) throw StateError('ACCOUNT_NOT_FOUND');

      final prev = ((rows.first['balance'] as num?) ?? 0).toDouble();
      final next = _r2(prev + (isIncome ? cleanAmount : -cleanAmount));

      await txn.update(
        'accounts',
        {'balance': next},
        where: 'id = ?',
        whereArgs: [accountId],
      );

      await txn.insert('account_transactions', {
        'account_id': accountId,
        'type': isIncome ? 'income' : 'expense',
        'direction': isIncome ? 'in' : 'out',
        'category': category,
        'amount': cleanAmount,
        'description': description.trim().isEmpty ? category : description.trim(),
        'created_at': DateTime.now().toIso8601String(),
      });
    });

    _notifyChanged();
  }

  Future<void> transferBetweenAccountsTransaction({
    required int fromAccountId,
    required int toAccountId,
    required double amount,
    required String description,
  }) async {
    if (fromAccountId == toAccountId) {
      throw StateError('SAME_ACCOUNT_TRANSFER');
    }
    final cleanAmount = SecurityService.sanitizePositiveAmount(amount);
    if (cleanAmount <= 0) return;

    final db = await _db;
    await db.transaction((txn) async {
      final fromRows = await txn.query(
        'accounts',
        where: 'id = ?',
        whereArgs: [fromAccountId],
        limit: 1,
      );
      final toRows = await txn.query(
        'accounts',
        where: 'id = ?',
        whereArgs: [toAccountId],
        limit: 1,
      );
      if (fromRows.isEmpty || toRows.isEmpty) {
        throw StateError('ACCOUNT_NOT_FOUND');
      }

      final fromName = (fromRows.first['name'] as String?) ?? '';
      final toName = (toRows.first['name'] as String?) ?? '';
      final fromPrev = ((fromRows.first['balance'] as num?) ?? 0).toDouble();
      final toPrev = ((toRows.first['balance'] as num?) ?? 0).toDouble();

      await txn.update(
        'accounts',
        {'balance': _r2(fromPrev - cleanAmount)},
        where: 'id = ?',
        whereArgs: [fromAccountId],
      );
      await txn.update(
        'accounts',
        {'balance': _r2(toPrev + cleanAmount)},
        where: 'id = ?',
        whereArgs: [toAccountId],
      );

      final nowIso = DateTime.now().toIso8601String();
      final note = description.trim().isEmpty ? 'Hesaplar Arası Virman' : description.trim();

      await txn.insert('account_transactions', {
        'account_id': fromAccountId,
        'related_account_id': toAccountId,
        'type': 'transfer_out',
        'direction': 'out',
        'category': 'Virman Çıkış',
        'amount': cleanAmount,
        'description': '$toName hesabına virman ($note)',
        'created_at': nowIso,
      });

      await txn.insert('account_transactions', {
        'account_id': toAccountId,
        'related_account_id': fromAccountId,
        'type': 'transfer_in',
        'direction': 'in',
        'category': 'Virman Giriş',
        'amount': cleanAmount,
        'description': '$fromName hesabından virman ($note)',
        'created_at': nowIso,
      });
    });

    _notifyChanged();
  }

  Future<List<AccountTransactionModel>> getAccountTransactions({
    int? accountId,
    DateTime? startDate,
    DateTime? endDate,
  }) async {
    final db = await _db;
    final where = <String>['1 = 1'];
    final args = <Object?>[];

    if (accountId != null) {
      where.add('at.account_id = ?');
      args.add(accountId);
    }
    if (startDate != null) {
      final s = DateTime(startDate.year, startDate.month, startDate.day);
      where.add('at.created_at >= ?');
      args.add(s.toIso8601String());
    }
    if (endDate != null) {
      final e = DateTime(
        endDate.year,
        endDate.month,
        endDate.day,
        23,
        59,
        59,
      );
      where.add('at.created_at <= ?');
      args.add(e.toIso8601String());
    }

    final rows = await db.rawQuery('''
      SELECT at.*, a.name AS account_name, ra.name AS related_account_name,
             c.name AS contact_name
      FROM account_transactions at
      INNER JOIN accounts a ON a.id = at.account_id
      LEFT JOIN accounts ra ON ra.id = at.related_account_id
      LEFT JOIN contacts c ON c.id = at.contact_id
      WHERE ${where.join(' AND ')}
      ORDER BY at.created_at DESC, at.id DESC
      LIMIT 250
    ''', args);

    return rows.map(AccountTransactionModel.fromMap).toList();
  }

  // ---------------------------------------------------------------------------
  // CHECKS & PROMISSORY NOTES (ÇEK & SENET)
  // ---------------------------------------------------------------------------
  Future<List<CheckNoteModel>> getChecks({
    String typeFilter = 'all', // 'all', 'received', 'issued'
    String statusFilter = 'all',
  }) async {
    final db = await _db;
    final where = <String>['1 = 1'];
    final args = <Object?>[];

    if (typeFilter != 'all') {
      where.add('cn.type = ?');
      args.add(typeFilter);
    }
    if (statusFilter != 'all') {
      where.add('cn.status = ?');
      args.add(statusFilter);
    }

    final rows = await db.rawQuery('''
      SELECT cn.*, c.name AS contact_name, a.name AS settled_account_name
      FROM checks_notes cn
      INNER JOIN contacts c ON c.id = cn.contact_id
      LEFT JOIN accounts a ON a.id = cn.settled_account_id
      WHERE ${where.join(' AND ')}
      ORDER BY cn.due_date ASC, cn.id DESC
    ''', args);

    return rows.map(CheckNoteModel.fromMap).toList();
  }

  Future<int> createCheckNote(CheckNoteModel check) async {
    final db = await _db;
    int id = 0;
    await db.transaction((txn) async {
      id = await txn.insert('checks_notes', check.toMap());
      if (check.status == 'paid' && check.settledAccountId != null) {
        await _settleCheckIntoAccount(
          txn,
          checkId: id,
          check: check,
          accountId: check.settledAccountId!,
        );
      }
    });
    _notifyChanged();
    return id;
  }

  /// Updates check status; if transitioning to 'paid', atomically credits/debits selected account!
  Future<void> updateCheckStatusTransaction({
    required int checkId,
    required String newStatus,
    int? targetAccountId,
  }) async {
    final db = await _db;
    await db.transaction((txn) async {
      final rows = await txn.rawQuery('''
        SELECT cn.*, c.name AS contact_name
        FROM checks_notes cn
        INNER JOIN contacts c ON c.id = cn.contact_id
        WHERE cn.id = ?
        LIMIT 1
      ''', [checkId]);
      if (rows.isEmpty) throw StateError('CHECK_NOT_FOUND');

      final existing = CheckNoteModel.fromMap(rows.first);
      if (existing.status == newStatus) return;

      if (newStatus == 'paid') {
        if (targetAccountId == null) {
          throw StateError('TARGET_ACCOUNT_REQUIRED');
        }
        if (existing.status != 'paid') {
          await _settleCheckIntoAccount(
            txn,
            checkId: checkId,
            check: existing,
            accountId: targetAccountId,
          );
        }
        await txn.update(
          'checks_notes',
          {
            'status': 'paid',
            'settled_account_id': targetAccountId,
          },
          where: 'id = ?',
          whereArgs: [checkId],
        );
      } else {
        await txn.update(
          'checks_notes',
          {'status': newStatus},
          where: 'id = ?',
          whereArgs: [checkId],
        );
      }
    });
    _notifyChanged();
  }

  Future<void> _settleCheckIntoAccount(
    DatabaseExecutor txn, {
    required int checkId,
    required CheckNoteModel check,
    required int accountId,
  }) async {
    final aRows = await txn.query(
      'accounts',
      where: 'id = ?',
      whereArgs: [accountId],
      limit: 1,
    );
    if (aRows.isEmpty) throw StateError('ACCOUNT_NOT_FOUND');

    final prevBal = ((aRows.first['balance'] as num?) ?? 0).toDouble();
    final isReceived = check.isReceived;
    final nextBal = _r2(prevBal + (isReceived ? check.amount : -check.amount));

    await txn.update(
      'accounts',
      {'balance': nextBal},
      where: 'id = ?',
      whereArgs: [accountId],
    );

    final docLabel = check.documentKind == 'promissory' ? 'Senet' : 'Çek';
    await txn.insert('account_transactions', {
      'account_id': accountId,
      'contact_id': check.contactId,
      'type': 'check_settlement',
      'direction': isReceived ? 'in' : 'out',
      'category': isReceived ? '$docLabel Tahsilatı' : '$docLabel Ödemesi',
      'amount': check.amount,
      'description':
          '${check.checkNo} (${check.bankName}) - ${check.contactName ?? ""}',
      'created_at': DateTime.now().toIso8601String(),
    });
  }

  Future<void> deleteCheckNote(int id) async {
    _requireAdmin('deleteCheckNote');
    final db = await _db;
    await db.delete('checks_notes', where: 'id = ?', whereArgs: [id]);
    _notifyChanged();
  }

  // ---------------------------------------------------------------------------
  // DASHBOARD & ANALYTICS REPORTS
  // ---------------------------------------------------------------------------
  Future<DashboardSummary> getDashboardSummary(DashboardPeriod period) async {
    final db = await _db;
    final now = DateTime.now();
    final todayStart = DateTime(now.year, now.month, now.day);

    final DateTime rangeStart = switch (period) {
      DashboardPeriod.daily => todayStart,
      DashboardPeriod.weekly => todayStart.subtract(const Duration(days: 6)),
      DashboardPeriod.monthly => todayStart.subtract(const Duration(days: 29)),
    };
    final rangeEnd = DateTime(now.year, now.month, now.day, 23, 59, 59);

    final report = await getSalesReport(rangeStart, rangeEnd);

    // Receivables & Payables
    final contacts = await getContacts();
    double receivables = 0.0;
    double payables = 0.0;
    final overdueList = <ContactModel>[];

    for (final c in contacts) {
      if (c.balance > 0.01) {
        receivables += c.balance;
        if (c.isOverdue) overdueList.add(c);
      } else if (c.balance < -0.01) {
        payables += c.balance.abs();
      }
    }
    overdueList.sort((a, b) => b.overdueDays(now).compareTo(a.overdueDays(now)));

    // Cash & Bank Liquidity
    final accRes = await db.rawQuery(
      'SELECT COALESCE(SUM(balance), 0) AS total_liq FROM accounts',
    );
    final totalCashAndBank =
        ((accRes.first['total_liq'] as num?) ?? 0).toDouble();

    // Critical Stock Products
    final criticalProducts = await getProducts(criticalOnly: true);

    // Trend Points for fl_chart
    final trendPoints = await _buildTrendPoints(db, period, now);

    return DashboardSummary(
      period: period,
      revenue: _r2(report.totalRevenue),
      netProfit: _r2(report.netProfit),
      salesCount: report.salesInvoiceCount,
      totalReceivables: _r2(receivables),
      totalPayables: _r2(payables),
      totalCashAndBank: _r2(totalCashAndBank),
      trendPoints: trendPoints,
      criticalProducts: criticalProducts,
      overdueContacts: overdueList,
    );
  }

  Future<List<DailyTrendPoint>> _buildTrendPoints(
    Database db,
    DashboardPeriod period,
    DateTime now,
  ) async {
    final today = DateTime(now.year, now.month, now.day);
    // For daily: show last 7 days so trend chart is always visually meaningful;
    // for weekly: 7 days; for monthly: 6 x 5-day buckets (30 days)
    final buckets = <({DateTime start, DateTime end, String label})>[];

    if (period == DashboardPeriod.monthly) {
      for (int i = 5; i >= 0; i--) {
        final endDay = today.subtract(Duration(days: i * 5));
        final startDay = endDay.subtract(const Duration(days: 4));
        final lbl =
            '${startDay.day.toString().padLeft(2, '0')}/${startDay.month.toString().padLeft(2, '0')}';
        buckets.add((
          start: startDay,
          end: DateTime(endDay.year, endDay.month, endDay.day, 23, 59, 59),
          label: lbl,
        ));
      }
    } else {
      for (int i = 6; i >= 0; i--) {
        final d = today.subtract(Duration(days: i));
        final lbl =
            '${d.day.toString().padLeft(2, '0')}.${d.month.toString().padLeft(2, '0')}';
        buckets.add((
          start: d,
          end: DateTime(d.year, d.month, d.day, 23, 59, 59),
          label: lbl,
        ));
      }
    }

    final points = <DailyTrendPoint>[];
    for (final b in buckets) {
      final rows = await db.rawQuery('''
        SELECT i.id, i.type, i.grand_total,
               COALESCE(SUM((ii.quantity * ii.unit_price) - ii.discount_amount), 0) AS net_sales,
               COALESCE(SUM(ii.quantity * ii.unit_cost), 0) AS cogs
        FROM invoices i
        LEFT JOIN invoice_items ii ON ii.invoice_id = i.id
        WHERE i.created_at >= ? AND i.created_at <= ?
          AND i.type IN ('sale', 'return_sale')
        GROUP BY i.id
      ''', [b.start.toIso8601String(), b.end.toIso8601String()]);

      double rev = 0;
      double prof = 0;
      int cnt = 0;
      for (final r in rows) {
        final t = r['type'] as String?;
        final gt = ((r['grand_total'] as num?) ?? 0).toDouble();
        final ns = ((r['net_sales'] as num?) ?? 0).toDouble();
        final cg = ((r['cogs'] as num?) ?? 0).toDouble();
        if (t == 'sale') {
          rev += gt;
          prof += (ns - cg);
          cnt++;
        } else if (t == 'return_sale') {
          rev -= gt;
          prof -= (ns - cg);
        }
      }

      points.add(
        DailyTrendPoint(
          label: b.label,
          date: b.start,
          revenue: _r2(rev.clamp(0.0, double.infinity)),
          profit: _r2(prof),
          salesCount: cnt,
        ),
      );
    }

    return points;
  }

  Future<SalesReportSummary> getSalesReport(
    DateTime startDate,
    DateTime endDate,
  ) async {
    final db = await _db;
    final start = DateTime(startDate.year, startDate.month, startDate.day);
    final end = DateTime(
      endDate.year,
      endDate.month,
      endDate.day,
      23,
      59,
      59,
    );

    final invRows = await db.query(
      'invoices',
      where: 'created_at >= ? AND created_at <= ?',
      whereArgs: [start.toIso8601String(), end.toIso8601String()],
    );

    int salesCount = 0;
    int purchaseCount = 0;
    int returnCount = 0;
    double totalRevenueInclVat = 0;
    double salesVatTotal = 0;
    double purchaseVatTotal = 0;

    for (final r in invRows) {
      final t = (r['type'] as String?) ?? 'sale';
      final gt = ((r['grand_total'] as num?) ?? 0).toDouble();
      final vt = ((r['vat_total'] as num?) ?? 0).toDouble();
      if (t == 'sale') {
        salesCount++;
        totalRevenueInclVat += gt;
        salesVatTotal += vt;
      } else if (t == 'return_sale') {
        returnCount++;
        totalRevenueInclVat -= gt;
        salesVatTotal -= vt;
      } else if (t == 'purchase') {
        purchaseCount++;
        purchaseVatTotal += vt;
      }
    }

    // Item-level breakdown for sold products & COGS
    final itemRows = await db.rawQuery('''
      SELECT ii.*, i.type AS invoice_type
      FROM invoice_items ii
      INNER JOIN invoices i ON i.id = ii.invoice_id
      WHERE i.created_at >= ? AND i.created_at <= ?
    ''', [start.toIso8601String(), end.toIso8601String()]);

    double netSalesExclVat = 0;
    double totalCogs = 0;
    final productAgg = <int, SoldProductBreakdown>{};
    final vatAgg = <double, ({double sBase, double sVat, double pBase, double pVat})>{};

    for (final r in itemRows) {
      final invType = (r['invoice_type'] as String?) ?? 'sale';
      final pid = (r['product_id'] as num).toInt();
      final pName = (r['product_name'] as String?) ?? '';
      final barcode = (r['barcode'] as String?) ?? '';
      final unit = (r['unit'] as String?) ?? 'Adet';
      final qty = ((r['quantity'] as num?) ?? 0).toDouble();
      final uCost = ((r['unit_cost'] as num?) ?? 0).toDouble();
      final uPrice = ((r['unit_price'] as num?) ?? 0).toDouble();
      final disc = ((r['discount_amount'] as num?) ?? 0).toDouble();
      final vRate = ((r['vat_rate'] as num?) ?? 20).toDouble();
      final vAmt = ((r['vat_amount'] as num?) ?? 0).toDouble();

      final netBase = ((qty * uPrice) - disc).clamp(0.0, double.infinity);
      final costLine = qty * uCost;

      final prevVat = vatAgg[vRate] ?? (sBase: 0, sVat: 0, pBase: 0, pVat: 0);
      if (invType == 'sale') {
        netSalesExclVat += netBase;
        totalCogs += costLine;
        vatAgg[vRate] = (
          sBase: prevVat.sBase + netBase,
          sVat: prevVat.sVat + vAmt,
          pBase: prevVat.pBase,
          pVat: prevVat.pVat,
        );

        final prevP = productAgg[pid];
        productAgg[pid] = SoldProductBreakdown(
          productId: pid,
          productName: pName,
          barcode: barcode,
          unit: unit,
          quantitySold: (prevP?.quantitySold ?? 0) + qty,
          revenue: (prevP?.revenue ?? 0) + netBase,
          cost: (prevP?.cost ?? 0) + costLine,
          profit: (prevP?.profit ?? 0) + (netBase - costLine),
        );
      } else if (invType == 'return_sale') {
        netSalesExclVat -= netBase;
        totalCogs -= costLine;
        vatAgg[vRate] = (
          sBase: prevVat.sBase - netBase,
          sVat: prevVat.sVat - vAmt,
          pBase: prevVat.pBase,
          pVat: prevVat.pVat,
        );
      } else if (invType == 'purchase') {
        vatAgg[vRate] = (
          sBase: prevVat.sBase,
          sVat: prevVat.sVat,
          pBase: prevVat.pBase + netBase,
          pVat: prevVat.pVat + vAmt,
        );
      }
    }

    // Operating expenses & standalone income from account_transactions
    final expRows = await db.rawQuery('''
      SELECT type, COALESCE(SUM(amount), 0) AS total
      FROM account_transactions
      WHERE created_at >= ? AND created_at <= ?
        AND type IN ('expense', 'income')
      GROUP BY type
    ''', [start.toIso8601String(), end.toIso8601String()]);

    double opExpenses = 0;
    double otherIncome = 0;
    for (final r in expRows) {
      if (r['type'] == 'expense') {
        opExpenses = ((r['total'] as num?) ?? 0).toDouble();
      } else if (r['type'] == 'income') {
        otherIncome = ((r['total'] as num?) ?? 0).toDouble();
      }
    }

    final grossProfit = _r2(netSalesExclVat - totalCogs);
    final netProfit = _r2(grossProfit + otherIncome - opExpenses);

    final soldList = productAgg.values.toList()
      ..sort((a, b) => b.revenue.compareTo(a.revenue));

    final vatList = vatAgg.entries
        .map(
          (e) => VatRateBreakdown(
            vatRate: e.key,
            salesBase: _r2(e.value.sBase),
            salesVat: _r2(e.value.sVat),
            purchaseBase: _r2(e.value.pBase),
            purchaseVat: _r2(e.value.pVat),
          ),
        )
        .toList()
      ..sort((a, b) => a.vatRate.compareTo(b.vatRate));

    return SalesReportSummary(
      startDate: start,
      endDate: end,
      totalRevenue: _r2(totalRevenueInclVat),
      netSalesExclVat: _r2(netSalesExclVat),
      totalCostOfGoods: _r2(totalCogs),
      grossProfit: grossProfit,
      operatingExpenses: _r2(opExpenses),
      otherIncome: _r2(otherIncome),
      netProfit: netProfit,
      salesVatTotal: _r2(salesVatTotal),
      purchaseVatTotal: _r2(purchaseVatTotal),
      salesInvoiceCount: salesCount,
      purchaseInvoiceCount: purchaseCount,
      returnInvoiceCount: returnCount,
      soldProducts: soldList,
      vatBreakdowns: vatList,
    );
  }

  /// Cashier-safe intraday sales summary (NO cost, NO profit, NO total vault cash exposed!)
  Future<({int count, double totalAmount, List<InvoiceModel> invoices})>
      getStaffTodaySalesSummary() async {
    final now = DateTime.now();
    final todayStart = DateTime(now.year, now.month, now.day);
    final invoices = await getInvoices(
      typeFilter: 'sale',
      startDate: todayStart,
      endDate: now,
    );
    double sum = 0;
    for (final inv in invoices) {
      sum += inv.grandTotal;
    }
    return (count: invoices.length, totalAmount: _r2(sum), invoices: invoices);
  }

  // ---------------------------------------------------------------------------
  // SMS & CAMPAIGN AUTOMATION
  // ---------------------------------------------------------------------------
  Future<List<ContactModel>> getOverdueContacts({int minOverdueDays = 1}) async {
    final all = await getContacts(filter: 'customer');
    final now = DateTime.now();
    final filtered = all
        .where((c) => !c.isWalkIn && c.overdueDays(now) >= minOverdueDays)
        .toList()
      ..sort((a, b) => b.overdueDays(now).compareTo(a.overdueDays(now)));
    return filtered;
  }

  Future<void> logSentSmsBatch(List<SmsLogModel> logs) async {
    if (logs.isEmpty) return;
    final db = await _db;
    await db.transaction((txn) async {
      for (final log in logs) {
        await txn.insert('sms_logs', log.toMap());
      }
    });
    _notifyChanged();
  }

  Future<List<SmsLogModel>> getSmsLogs() async {
    final db = await _db;
    final rows = await db.query(
      'sms_logs',
      orderBy: 'created_at DESC, id DESC',
      limit: 200,
    );
    return rows.map(SmsLogModel.fromMap).toList();
  }

  // ---------------------------------------------------------------------------
  // LIVE SQLITE DATABASE SCHEMA (sqlite_master + PRAGMA)
  // ---------------------------------------------------------------------------
  Future<List<SchemaTableInfo>> inspectLiveDatabaseSchema() async {
    final db = await _db;
    final masterRows = await db.rawQuery('''
      SELECT name, sql
      FROM sqlite_master
      WHERE type = 'table'
        AND name NOT LIKE 'sqlite_%'
        AND name NOT LIKE 'android_%'
      ORDER BY name ASC
    ''');

    final tables = <SchemaTableInfo>[];
    for (final m in masterRows) {
      final tableName = (m['name'] as String?) ?? '';
      if (tableName.isEmpty) continue;
      final createSql = (m['sql'] as String?) ?? '';

      final fkRows = await db.rawQuery("PRAGMA foreign_key_list('$tableName')");
      final fks = fkRows
          .map(
            (fk) => SchemaForeignKeyInfo(
              id: ((fk['id'] as num?) ?? 0).toInt(),
              fromColumn: (fk['from'] as String?) ?? '',
              toTable: (fk['table'] as String?) ?? '',
              toColumn: (fk['to'] as String?) ?? 'id',
              onUpdate: (fk['on_update'] as String?) ?? 'NO ACTION',
              onDelete: (fk['on_delete'] as String?) ?? 'NO ACTION',
            ),
          )
          .toList();

      final fkByCol = {for (final fk in fks) fk.fromColumn: fk};

      final colRows = await db.rawQuery("PRAGMA table_info('$tableName')");
      final cols = colRows.map((c) {
        final colName = (c['name'] as String?) ?? '';
        final fkMatch = fkByCol[colName];
        return SchemaColumnInfo(
          cid: ((c['cid'] as num?) ?? 0).toInt(),
          name: colName,
          type: ((c['type'] as String?) ?? 'TEXT').toUpperCase(),
          notNull: ((c['notnull'] as num?) ?? 0) == 1,
          defaultValue: c['dflt_value']?.toString(),
          isPrimaryKey: ((c['pk'] as num?) ?? 0) > 0,
          isForeignKey: fkMatch != null,
          referencedTable: fkMatch?.toTable,
          referencedColumn: fkMatch?.toColumn,
        );
      }).toList();

      final cntRes = await db.rawQuery(
        'SELECT COUNT(*) AS cnt FROM "$tableName"',
      );
      final rowCount = ((cntRes.first['cnt'] as num?) ?? 0).toInt();

      tables.add(
        SchemaTableInfo(
          name: tableName,
          createSql: createSql,
          rowCount: rowCount,
          columns: cols,
          foreignKeys: fks,
        ),
      );
    }

    return tables;
  }

  Future<List<Map<String, Object?>>> fetchTableSampleRows(
    String tableName, {
    int limit = 20,
  }) async {
    _requireAdmin('fetchTableSampleRows');
    if (!RegExp(r'^[a-z_]+$').hasMatch(tableName)) {
      return [];
    }
    final db = await _db;
    final valid = await db.rawQuery(
      "SELECT name FROM sqlite_master WHERE type='table' AND name = ?",
      [tableName],
    );
    if (valid.isEmpty) return [];
    final safeLimit = limit.clamp(1, 100);
    return db.rawQuery(
      'SELECT * FROM "$tableName" ORDER BY rowid DESC LIMIT ?',
      [safeLimit],
    );
  }
}
