import 'package:sqflite/sqflite.dart';

class SeedData {
  SeedData._();

  static double _r2(double v) => (v * 100.0).roundToDouble() / 100.0;

  static Future<void> populate(DatabaseExecutor txn) async {
    final now = DateTime.now();
    DateTime daysAgo(int d, {int hour = 11, int minute = 20}) {
      final base = now.subtract(Duration(days: d));
      return DateTime(base.year, base.month, base.day, hour, minute);
    }

    DateTime daysFromNow(int d) {
      final base = now.add(Duration(days: d));
      return DateTime(base.year, base.month, base.day, 17, 0);
    }

    // 1. CATEGORIES (3 core categories: Elektronik, Market, Ofis)
    final catElektronik = await txn.insert('categories', {
      'name': 'Elektronik & Aksesuar',
      'color_hex': '#4F46E5',
      'created_at': daysAgo(45).toIso8601String(),
    });
    final catMarket = await txn.insert('categories', {
      'name': 'Market & Gıda',
      'color_hex': '#10B981',
      'created_at': daysAgo(45).toIso8601String(),
    });
    final catOfis = await txn.insert('categories', {
      'name': 'Ofis & Kırtasiye',
      'color_hex': '#F59E0B',
      'created_at': daysAgo(45).toIso8601String(),
    });

    // 2. 15 PRODUCTS with real valid EAN-13 barcodes (3 below critical stock!)
    final productsSeed = <Map<String, Object?>>[
      {
        'category_id': catElektronik,
        'name': 'Logitech M185 Kablosuz Mouse',
        'barcode': '8690504011200',
        'unit': 'Adet',
        'purchase_price': 340.0,
        'sale_price': 549.0,
        'vat_rate': 20.0,
        'stock_quantity': 24.0,
        'critical_stock': 5.0,
      },
      {
        'category_id': catElektronik,
        'name': 'Anker 20W USB-C Hızlı Şarj Adaptörü',
        'barcode': '8690504011217',
        'unit': 'Adet',
        'purchase_price': 410.0,
        'sale_price': 675.0,
        'vat_rate': 20.0,
        'stock_quantity': 2.0, // CRITICAL #1 (2 <= 6)
        'critical_stock': 6.0,
      },
      {
        'category_id': catElektronik,
        'name': 'Baseus Örgülü Type-C Kablo 1.5m',
        'barcode': '8690504011224',
        'unit': 'Adet',
        'purchase_price': 135.0,
        'sale_price': 249.0,
        'vat_rate': 20.0,
        'stock_quantity': 38.0,
        'critical_stock': 10.0,
      },
      {
        'category_id': catElektronik,
        'name': 'SanDisk Ultra 64GB USB 3.2 Bellek',
        'barcode': '8690504011231',
        'unit': 'Adet',
        'purchase_price': 215.0,
        'sale_price': 369.0,
        'vat_rate': 20.0,
        'stock_quantity': 16.0,
        'critical_stock': 5.0,
      },
      {
        'category_id': catElektronik,
        'name': 'JBL Tune 520BT Bluetooth Kulaklık',
        'barcode': '8690504011248',
        'unit': 'Adet',
        'purchase_price': 1290.0,
        'sale_price': 1890.0,
        'vat_rate': 20.0,
        'stock_quantity': 1.0, // CRITICAL #2 (1 <= 4)
        'critical_stock': 4.0,
      },
      {
        'category_id': catMarket,
        'name': 'Mehmet Efendi Türk Kahvesi 250g',
        'barcode': '8690627001053',
        'unit': 'Adet',
        'purchase_price': 92.0,
        'sale_price': 139.0,
        'vat_rate': 1.0,
        'stock_quantity': 45.0,
        'critical_stock': 12.0,
      },
      {
        'category_id': catMarket,
        'name': 'Çaykur Tiryaki Karadeniz Çayı 1 Kg',
        'barcode': '8690572000106',
        'unit': 'Kg',
        'purchase_price': 168.0,
        'sale_price': 235.0,
        'vat_rate': 1.0,
        'stock_quantity': 30.0,
        'critical_stock': 8.0,
      },
      {
        'category_id': catMarket,
        'name': 'Erikli Doğal Kaynak Suyu 0.5L (12\'li Koli)',
        'barcode': '8690555001120',
        'unit': 'Koli',
        'purchase_price': 58.0,
        'sale_price': 92.0,
        'vat_rate': 1.0,
        'stock_quantity': 3.0, // CRITICAL #3 (3 <= 10)
        'critical_stock': 10.0,
      },
      {
        'category_id': catMarket,
        'name': 'Ülker Çikolatalı Gofret 36\'lı Koli',
        'barcode': '8690504024101',
        'unit': 'Koli',
        'purchase_price': 245.0,
        'sale_price': 360.0,
        'vat_rate': 1.0,
        'stock_quantity': 19.0,
        'critical_stock': 5.0,
      },
      {
        'category_id': catMarket,
        'name': 'Tariş Sızma Zeytinyağı 2L Teneke',
        'barcode': '8690512004201',
        'unit': 'Adet',
        'purchase_price': 540.0,
        'sale_price': 765.0,
        'vat_rate': 1.0,
        'stock_quantity': 14.0,
        'critical_stock': 4.0,
      },
      {
        'category_id': catOfis,
        'name': 'Navigator A4 Fotokopi Kağıdı 80gr (5\'li Koli)',
        'barcode': '8690801001050',
        'unit': 'Koli',
        'purchase_price': 520.0,
        'sale_price': 740.0,
        'vat_rate': 20.0,
        'stock_quantity': 22.0,
        'critical_stock': 6.0,
      },
      {
        'category_id': catOfis,
        'name': 'Termal POS Yazar Kasa Rulosu 56x16m (10\'lu)',
        'barcode': '8690801002101',
        'unit': 'Adet',
        'purchase_price': 85.0,
        'sale_price': 145.0,
        'vat_rate': 20.0,
        'stock_quantity': 34.0,
        'critical_stock': 10.0,
      },
      {
        'category_id': catOfis,
        'name': 'Faber-Castell Grip 1347 Versatil Kalem',
        'barcode': '8690826013471',
        'unit': 'Adet',
        'purchase_price': 110.0,
        'sale_price': 185.0,
        'vat_rate': 10.0,
        'stock_quantity': 28.0,
        'critical_stock': 8.0,
      },
      {
        'category_id': catOfis,
        'name': 'Leitz Geniş Klasör Plastik A4 Mavi',
        'barcode': '8690801003306',
        'unit': 'Adet',
        'purchase_price': 96.0,
        'sale_price': 159.0,
        'vat_rate': 20.0,
        'stock_quantity': 40.0,
        'critical_stock': 10.0,
      },
      {
        'category_id': catOfis,
        'name': '3M Post-it Yapışkanlı Not Kağıdı Seti',
        'barcode': '8690801004457',
        'unit': 'Adet',
        'purchase_price': 64.0,
        'sale_price': 115.0,
        'vat_rate': 20.0,
        'stock_quantity': 26.0,
        'critical_stock': 6.0,
      },
    ];

    final productIds = <int>[];
    for (final p in productsSeed) {
      final id = await txn.insert('products', {
        ...p,
        'is_active': 1,
        'created_at': daysAgo(40).toIso8601String(),
      });
      productIds.add(id);

      final qty = (p['stock_quantity'] as num).toDouble();
      await txn.insert('stock_movements', {
        'product_id': id,
        'invoice_id': null,
        'type': 'in',
        'quantity_change': qty,
        'previous_stock': 0.0,
        'new_stock': qty,
        'note': 'Açılış Devir Stoğu',
        'created_at': daysAgo(40).toIso8601String(),
      });
    }

    // 3. 9 CONTACTS (Walk-in + 5 Customers [3 overdue by 5, 14, 32 days!] + 3 Suppliers)
    final cPerakende = await txn.insert('contacts', {
      'type': 'customer',
      'name': 'Perakende Müşteri',
      'phone': '',
      'email': '',
      'tax_no': '11111111111',
      'address': 'Mağaza İçi Peşin Satış',
      'payment_term_days': 0,
      'balance': 0.0,
      'oldest_unpaid_due_date': null,
      'kvkk_consent': 1,
      'is_walk_in': 1,
      'created_at': daysAgo(45).toIso8601String(),
    });

    // Overdue by 5 days!
    final cKuzey = await txn.insert('contacts', {
      'type': 'customer',
      'name': 'Kuzey Yıldızı Mimarlık Ltd. Şti.',
      'phone': '+905324102233',
      'email': 'muhasebe@kuzeyyildizi.com.tr',
      'tax_no': '5980412365',
      'address': 'Maslak Mah. Büyükdere Cad. No:145 Sarıyer / İstanbul',
      'payment_term_days': 15,
      'balance': 0.0,
      'oldest_unpaid_due_date': daysAgo(5).toIso8601String(),
      'kvkk_consent': 1,
      'is_walk_in': 0,
      'created_at': daysAgo(42).toIso8601String(),
    });

    // Overdue by 14 days!
    final cAnadolu = await txn.insert('contacts', {
      'type': 'customer',
      'name': 'Anadolu Gurme Kafe & Restoran',
      'phone': '+905336884512',
      'email': 'finans@anadolugurme.com.tr',
      'tax_no': '0740852149',
      'address': 'Moda Cad. No:68 Kadıköy / İstanbul',
      'payment_term_days': 10,
      'balance': 0.0,
      'oldest_unpaid_due_date': daysAgo(14).toIso8601String(),
      'kvkk_consent': 1,
      'is_walk_in': 0,
      'created_at': daysAgo(42).toIso8601String(),
    });

    // Overdue by 32 days!
    final cMarmara = await txn.insert('contacts', {
      'type': 'customer',
      'name': 'Marmara Dijital Ajans A.Ş.',
      'phone': '+905427193088',
      'email': 'odeme@marmaradijital.com',
      'tax_no': '6120987451',
      'address': 'Nilüfer Organize Sanayi Bölgesi 4. Cad. Bursa',
      'payment_term_days': 7,
      'balance': 0.0,
      'oldest_unpaid_due_date': daysAgo(32).toIso8601String(),
      'kvkk_consent': 1,
      'is_walk_in': 0,
      'created_at': daysAgo(44).toIso8601String(),
    });

    // Customer with non-overdue receivable (due in 10 days)
    final cEge = await txn.insert('contacts', {
      'type': 'customer',
      'name': 'Ege Teknoloji Mağazacılık',
      'phone': '+905358901470',
      'email': 'satinalma@egetekno.com.tr',
      'tax_no': '3250654789',
      'address': 'Alsancak Kıbrıs Şehitleri Cad. No:92 Konak / İzmir',
      'payment_term_days': 15,
      'balance': 0.0,
      'oldest_unpaid_due_date': daysFromNow(10).toIso8601String(),
      'kvkk_consent': 1,
      'is_walk_in': 0,
      'created_at': daysAgo(35).toIso8601String(),
    });

    final cBireysel = await txn.insert('contacts', {
      'type': 'customer',
      'name': 'Selin Demir (Serbest Muhasebeci)',
      'phone': '+905309441122',
      'email': 'selin.demir@smmm.org.tr',
      'tax_no': '28456197302',
      'address': 'Çankaya Tunalı Hilmi Cad. No:31 Ankara',
      'payment_term_days': 15,
      'balance': 0.0,
      'oldest_unpaid_due_date': null,
      'kvkk_consent': 1,
      'is_walk_in': 0,
      'created_at': daysAgo(30).toIso8601String(),
    });

    // 3 Suppliers
    final sTekno = await txn.insert('contacts', {
      'type': 'supplier',
      'name': 'Boğaziçi Bilişim Dağıtım A.Ş.',
      'phone': '+902123458899',
      'email': 'siparis@bogazicibilisim.com.tr',
      'tax_no': '1780546932',
      'address': 'Perpa Ticaret Merkezi A Blok Kat:8 Şişli / İstanbul',
      'payment_term_days': 30,
      'balance': 0.0,
      'oldest_unpaid_due_date': null,
      'kvkk_consent': 1,
      'is_walk_in': 0,
      'created_at': daysAgo(45).toIso8601String(),
    });

    final sGida = await txn.insert('contacts', {
      'type': 'supplier',
      'name': 'Bereket Toptan Gıda Pazarlama',
      'phone': '+902164427710',
      'email': 'sevkiyat@berekettoptan.com.tr',
      'tax_no': '1640328910',
      'address': 'Rami Kuru Gıda Hali L Blok No:14 Eyüpsultan / İstanbul',
      'payment_term_days': 21,
      'balance': 0.0,
      'oldest_unpaid_due_date': null,
      'kvkk_consent': 1,
      'is_walk_in': 0,
      'created_at': daysAgo(45).toIso8601String(),
    });

    final sKirtasiye = await txn.insert('contacts', {
      'type': 'supplier',
      'name': 'Merkez Ofis & Kağıtçılık Sanayi',
      'phone': '+902126591234',
      'email': 'info@merkezofiskagit.com.tr',
      'tax_no': '6180234567',
      'address': 'İstoç Ticaret Merkezi 18. Ada No:42 Bağcılar / İstanbul',
      'payment_term_days': 30,
      'balance': 0.0,
      'oldest_unpaid_due_date': null,
      'kvkk_consent': 1,
      'is_walk_in': 0,
      'created_at': daysAgo(45).toIso8601String(),
    });

    // 4. 2 CASH + 2 BANK ACCOUNTS
    double balAnaKasa = 28500.0;
    double balPosKasa = 12400.0;
    double balGaranti = 94500.0;
    double balIsBank = 62000.0;

    final accAnaKasa = await txn.insert('accounts', {
      'type': 'cash',
      'name': 'Merkez Ana Kasa',
      'bank_name': '',
      'iban': '',
      'currency': 'TRY',
      'balance': balAnaKasa,
      'is_default': 1,
      'created_at': daysAgo(45).toIso8601String(),
    });

    final accPosKasa = await txn.insert('accounts', {
      'type': 'cash',
      'name': 'Mağaza Günlük Kasa',
      'bank_name': '',
      'iban': '',
      'currency': 'TRY',
      'balance': balPosKasa,
      'is_default': 0,
      'created_at': daysAgo(45).toIso8601String(),
    });

    final accGaranti = await txn.insert('accounts', {
      'type': 'bank',
      'name': 'Garanti BBVA Ticari POS',
      'bank_name': 'Garanti BBVA',
      'iban': 'TR42 0006 2000 4180 0006 2984 11',
      'currency': 'TRY',
      'balance': balGaranti,
      'is_default': 1,
      'created_at': daysAgo(45).toIso8601String(),
    });

    final accIsBank = await txn.insert('accounts', {
      'type': 'bank',
      'name': 'Türkiye İş Bankası Kurumsal',
      'bank_name': 'Türkiye İş Bankası',
      'iban': 'TR89 0006 4000 0011 2450 7781 03',
      'currency': 'TRY',
      'balance': balIsBank,
      'is_default': 0,
      'created_at': daysAgo(45).toIso8601String(),
    });

    final accBalances = <int, double>{
      accAnaKasa: balAnaKasa,
      accPosKasa: balPosKasa,
      accGaranti: balGaranti,
      accIsBank: balIsBank,
    };
    final contactBalances = <int, double>{
      cPerakende: 0.0,
      cKuzey: 0.0,
      cAnadolu: 0.0,
      cMarmara: 0.0,
      cEge: 0.0,
      cBireysel: 0.0,
      sTekno: 0.0,
      sGida: 0.0,
      sKirtasiye: 0.0,
    };

    // Helper to seed an invoice and keep balances 100% transactionally consistent
    int invCounter = 1001;
    Future<void> seedInvoice({
      required String type, // 'sale' | 'purchase'
      required int contactId,
      required DateTime date,
      required String paymentMethod, // 'cash' | 'bank' | 'credit'
      int? accountId,
      DateTime? dueDate,
      required List<({int pIdx, double qty, double discount})> lines,
      String notes = '',
      String role = 'admin',
    }) async {
      final prefix = type == 'sale' ? 'SAT' : 'ALS';
      final invoiceNo = '$prefix-2026-${invCounter++}';

      double subtotal = 0;
      double discountTotal = 0;
      double vatTotal = 0;
      double grandTotal = 0;

      final builtLines = <Map<String, Object?>>[];
      for (final l in lines) {
        final pMap = productsSeed[l.pIdx];
        final cost = (pMap['purchase_price'] as num).toDouble();
        final price = type == 'sale'
            ? (pMap['sale_price'] as num).toDouble()
            : cost;
        final vatRate = (pMap['vat_rate'] as num).toDouble();
        final gross = _r2(l.qty * price);
        final disc = _r2(l.discount);
        final net = _r2((gross - disc).clamp(0.0, double.infinity));
        final vat = _r2(net * (vatRate / 100.0));
        final total = _r2(net + vat);

        subtotal = _r2(subtotal + gross);
        discountTotal = _r2(discountTotal + disc);
        vatTotal = _r2(vatTotal + vat);
        grandTotal = _r2(grandTotal + total);

        builtLines.add({
          'product_id': productIds[l.pIdx],
          'product_name': pMap['name'],
          'barcode': pMap['barcode'],
          'unit': pMap['unit'],
          'quantity': l.qty,
          'unit_cost': cost,
          'unit_price': price,
          'discount_amount': disc,
          'vat_rate': vatRate,
          'vat_amount': vat,
          'line_total': total,
        });
      }

      final paidAmount = paymentMethod == 'credit' ? 0.0 : grandTotal;
      final invId = await txn.insert('invoices', {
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
        'created_by_role': role,
        'created_at': date.toIso8601String(),
      });

      for (final item in builtLines) {
        await txn.insert('invoice_items', {
          'invoice_id': invId,
          ...item,
        });
      }

      if (paymentMethod != 'credit' && accountId != null) {
        final isSale = type == 'sale';
        final newAccBal = _r2(
          accBalances[accountId]! + (isSale ? grandTotal : -grandTotal),
        );
        accBalances[accountId] = newAccBal;
        await txn.update(
          'accounts',
          {'balance': newAccBal},
          where: 'id = ?',
          whereArgs: [accountId],
        );
        await txn.insert('account_transactions', {
          'account_id': accountId,
          'related_account_id': null,
          'invoice_id': invId,
          'contact_id': contactId,
          'type': isSale ? 'sale' : 'purchase',
          'direction': isSale ? 'in' : 'out',
          'category': isSale ? 'Satış Tahsilatı' : 'Mal Alımı',
          'amount': grandTotal,
          'description': '$invoiceNo Fatura Ödemesi',
          'created_at': date.toIso8601String(),
        });
      } else if (paymentMethod == 'credit') {
        final isSale = type == 'sale';
        final newContactBal = _r2(
          contactBalances[contactId]! + (isSale ? grandTotal : -grandTotal),
        );
        contactBalances[contactId] = newContactBal;
        await txn.update(
          'contacts',
          {'balance': newContactBal},
          where: 'id = ?',
          whereArgs: [contactId],
        );
        await txn.insert('contact_transactions', {
          'contact_id': contactId,
          'invoice_id': invId,
          'account_id': null,
          'type': isSale ? 'debit' : 'credit',
          'amount': grandTotal,
          'balance_after': newContactBal,
          'due_date': dueDate?.toIso8601String(),
          'description': '$invoiceNo Vadeli ${isSale ? "Satış" : "Alış"} Faturası',
          'created_at': date.toIso8601String(),
        });
      }
    }

    // 5. 14 INVOICES across the last 39 days (including 3 overdue credit sales!)
    // Overdue 32 days ago due (invoice 39 days ago with 7-day term -> due 32 days ago!)
    await seedInvoice(
      type: 'sale',
      contactId: cMarmara,
      date: daysAgo(39, hour: 14),
      paymentMethod: 'credit',
      dueDate: daysAgo(32),
      notes: 'Ajans donanım ve ofis sarf siparişi',
      lines: [
        (pIdx: 0, qty: 6, discount: 100),
        (pIdx: 4, qty: 3, discount: 0),
        (pIdx: 10, qty: 4, discount: 0),
      ],
    );

    // Overdue 14 days ago due (invoice 24 days ago with 10-day term -> due 14 days ago!)
    await seedInvoice(
      type: 'sale',
      contactId: cAnadolu,
      date: daysAgo(24, hour: 10),
      paymentMethod: 'credit',
      dueDate: daysAgo(14),
      notes: 'Kafe aylık çay, kahve ve zeytinyağı tedariği',
      lines: [
        (pIdx: 5, qty: 18, discount: 0),
        (pIdx: 6, qty: 12, discount: 80),
        (pIdx: 9, qty: 5, discount: 0),
      ],
    );

    // Purchase 22 days ago from Boğaziçi Bilişim (partly credit)
    await seedInvoice(
      type: 'purchase',
      contactId: sTekno,
      date: daysAgo(22, hour: 9),
      paymentMethod: 'credit',
      dueDate: daysFromNow(8),
      notes: 'Elektronik aksesuar stok yenileme',
      lines: [
        (pIdx: 0, qty: 15, discount: 0),
        (pIdx: 2, qty: 25, discount: 0),
        (pIdx: 3, qty: 12, discount: 0),
      ],
    );

    // Overdue 5 days ago due (invoice 20 days ago with 15-day term -> due 5 days ago!)
    await seedInvoice(
      type: 'sale',
      contactId: cKuzey,
      date: daysAgo(20, hour: 15),
      paymentMethod: 'credit',
      dueDate: daysAgo(5),
      notes: 'Mimarlık ofisi kırtasiye ve çevre birimleri',
      lines: [
        (pIdx: 10, qty: 5, discount: 50),
        (pIdx: 13, qty: 15, discount: 0),
        (pIdx: 0, qty: 4, discount: 0),
      ],
    );

    // Purchase 17 days ago paid via Bank
    await seedInvoice(
      type: 'purchase',
      contactId: sGida,
      date: daysAgo(17, hour: 11),
      paymentMethod: 'bank',
      accountId: accIsBank,
      notes: 'Market reyonu toptan alım',
      lines: [
        (pIdx: 5, qty: 30, discount: 0),
        (pIdx: 8, qty: 15, discount: 0),
      ],
    );

    // Sale 14 days ago (Bank POS)
    await seedInvoice(
      type: 'sale',
      contactId: cBireysel,
      date: daysAgo(14, hour: 16),
      paymentMethod: 'bank',
      accountId: accGaranti,
      lines: [
        (pIdx: 10, qty: 2, discount: 0),
        (pIdx: 12, qty: 4, discount: 0),
        (pIdx: 13, qty: 8, discount: 0),
      ],
    );

    // Sale 10 days ago (Cash)
    await seedInvoice(
      type: 'sale',
      contactId: cPerakende,
      date: daysAgo(10, hour: 13),
      paymentMethod: 'cash',
      accountId: accPosKasa,
      role: 'staff',
      lines: [
        (pIdx: 2, qty: 3, discount: 0),
        (pIdx: 5, qty: 4, discount: 0),
        (pIdx: 8, qty: 2, discount: 0),
      ],
    );

    // Credit Sale 6 days ago (due in 10 days - active receivable, not overdue)
    await seedInvoice(
      type: 'sale',
      contactId: cEge,
      date: daysAgo(5, hour: 12),
      paymentMethod: 'credit',
      dueDate: daysFromNow(10),
      notes: 'Mağaza aksesuar sevkiyatı',
      lines: [
        (pIdx: 1, qty: 5, discount: 0),
        (pIdx: 3, qty: 6, discount: 0),
        (pIdx: 2, qty: 8, discount: 50),
      ],
    );

    // Purchase 4 days ago from Kırtasiye supplier (Cash)
    await seedInvoice(
      type: 'purchase',
      contactId: sKirtasiye,
      date: daysAgo(4, hour: 10),
      paymentMethod: 'cash',
      accountId: accAnaKasa,
      lines: [
        (pIdx: 11, qty: 20, discount: 0),
        (pIdx: 14, qty: 18, discount: 0),
      ],
    );

    // Sale 3 days ago (Bank POS)
    await seedInvoice(
      type: 'sale',
      contactId: cPerakende,
      date: daysAgo(3, hour: 17),
      paymentMethod: 'bank',
      accountId: accGaranti,
      role: 'staff',
      lines: [
        (pIdx: 4, qty: 1, discount: 0),
        (pIdx: 1, qty: 2, discount: 0),
        (pIdx: 11, qty: 3, discount: 0),
      ],
    );

    // Sale 2 days ago (Cash)
    await seedInvoice(
      type: 'sale',
      contactId: cBireysel,
      date: daysAgo(2, hour: 14),
      paymentMethod: 'cash',
      accountId: accAnaKasa,
      lines: [
        (pIdx: 9, qty: 2, discount: 0),
        (pIdx: 6, qty: 3, discount: 0),
        (pIdx: 14, qty: 4, discount: 0),
      ],
    );

    // Sale Yesterday (Bank POS)
    await seedInvoice(
      type: 'sale',
      contactId: cPerakende,
      date: daysAgo(1, hour: 15),
      paymentMethod: 'bank',
      accountId: accGaranti,
      role: 'staff',
      lines: [
        (pIdx: 0, qty: 2, discount: 0),
        (pIdx: 3, qty: 3, discount: 0),
        (pIdx: 7, qty: 4, discount: 0),
      ],
    );

    // Sale Today #1 (Cash - Cashier)
    await seedInvoice(
      type: 'sale',
      contactId: cPerakende,
      date: DateTime(now.year, now.month, now.day, 9, 45),
      paymentMethod: 'cash',
      accountId: accPosKasa,
      role: 'staff',
      lines: [
        (pIdx: 5, qty: 3, discount: 0),
        (pIdx: 2, qty: 2, discount: 0),
        (pIdx: 11, qty: 2, discount: 0),
      ],
    );

    // Sale Today #2 (Bank POS - Admin)
    await seedInvoice(
      type: 'sale',
      contactId: cBireysel,
      date: DateTime(now.year, now.month, now.day, 11, 15),
      paymentMethod: 'bank',
      accountId: accGaranti,
      role: 'admin',
      lines: [
        (pIdx: 0, qty: 2, discount: 50),
        (pIdx: 10, qty: 2, discount: 0),
        (pIdx: 12, qty: 3, discount: 0),
      ],
    );

    // 6. SAMPLE OPERATING EXPENSES (Kira & Elektrik)
    const rentAmount = 7500.0;
    accBalances[accIsBank] = _r2(accBalances[accIsBank]! - rentAmount);
    await txn.update(
      'accounts',
      {'balance': accBalances[accIsBank]},
      where: 'id = ?',
      whereArgs: [accIsBank],
    );
    await txn.insert('account_transactions', {
      'account_id': accIsBank,
      'type': 'expense',
      'direction': 'out',
      'category': 'Kira Gideri',
      'amount': rentAmount,
      'description': 'Mağaza & Depo Aylık Kira Ödemesi',
      'created_at': daysAgo(8, hour: 10).toIso8601String(),
    });

    const utilityAmount = 2350.0;
    accBalances[accAnaKasa] = _r2(accBalances[accAnaKasa]! - utilityAmount);
    await txn.update(
      'accounts',
      {'balance': accBalances[accAnaKasa]},
      where: 'id = ?',
      whereArgs: [accAnaKasa],
    );
    await txn.insert('account_transactions', {
      'account_id': accAnaKasa,
      'type': 'expense',
      'direction': 'out',
      'category': 'Elektrik & İnternet',
      'amount': utilityAmount,
      'description': 'CK Boğaziçi Elektrik ve Fiber İnternet Faturası',
      'created_at': daysAgo(6, hour: 16).toIso8601String(),
    });

    // 7. 5 CHECKS & PROMISSORY NOTES IN DIFFERENT STATES
    await txn.insert('checks_notes', {
      'type': 'received',
      'document_kind': 'check',
      'check_no': 'ÇK-884120',
      'bank_name': 'Yapı Kredi Bankası',
      'contact_id': cKuzey,
      'settled_account_id': null,
      'amount': 18500.0,
      'issue_date': daysAgo(15).toIso8601String(),
      'due_date': daysFromNow(12).toIso8601String(),
      'status': 'portfolio', // Portföyde
      'notes': 'Proje 2. taksit müşteri çeki',
      'created_at': daysAgo(15).toIso8601String(),
    });

    await txn.insert('checks_notes', {
      'type': 'received',
      'document_kind': 'check',
      'check_no': 'ÇK-552910',
      'bank_name': 'Akbank',
      'contact_id': cEge,
      'settled_account_id': null,
      'amount': 12400.0,
      'issue_date': daysAgo(20).toIso8601String(),
      'due_date': daysFromNow(3).toIso8601String(),
      'status': 'in_collection', // Tahsilde
      'notes': 'Garanti BBVA takas tahsilatına verildi',
      'created_at': daysAgo(20).toIso8601String(),
    });

    await txn.insert('checks_notes', {
      'type': 'received',
      'document_kind': 'check',
      'check_no': 'ÇK-310445',
      'bank_name': 'QNB Finansbank',
      'contact_id': cAnadolu,
      'settled_account_id': accGaranti,
      'amount': 9750.0,
      'issue_date': daysAgo(35).toIso8601String(),
      'due_date': daysAgo(5).toIso8601String(),
      'status': 'paid', // Ödendi
      'notes': 'Vadesinde banka hesabına tahsil edildi',
      'created_at': daysAgo(35).toIso8601String(),
    });

    await txn.insert('checks_notes', {
      'type': 'issued',
      'document_kind': 'check',
      'check_no': 'ÇK-901220',
      'bank_name': 'Türkiye İş Bankası',
      'contact_id': sTekno,
      'settled_account_id': null,
      'amount': 22000.0,
      'issue_date': daysAgo(12).toIso8601String(),
      'due_date': daysFromNow(18).toIso8601String(),
      'status': 'portfolio', // Verilen - Vadesi Bekleniyor
      'notes': 'Boğaziçi Bilişim donanım alım çeki',
      'created_at': daysAgo(12).toIso8601String(),
    });

    await txn.insert('checks_notes', {
      'type': 'received',
      'document_kind': 'promissory',
      'check_no': 'SNT-1042',
      'bank_name': 'Ticari Emre Muharrer Senet',
      'contact_id': cMarmara,
      'settled_account_id': null,
      'amount': 11200.0,
      'issue_date': daysAgo(40).toIso8601String(),
      'due_date': daysAgo(10).toIso8601String(),
      'status': 'endorsed', // Ciro Edildi
      'notes': 'Kağıt tedarikçisine ciro edildi',
      'created_at': daysAgo(40).toIso8601String(),
    });

    // 8. SAMPLE SMS LOGS
    await txn.insert('sms_logs', {
      'contact_id': cMarmara,
      'recipient_name': 'Marmara Dijital Ajans A.Ş.',
      'phone': '+905427193088',
      'campaign_type': 'overdue',
      'channel': 'api_netgsm',
      'message_body':
          'Sayın Marmara Dijital Ajans A.Ş., vadesi 30 günü aşan açık bakiyeniz için ödeme hatırlatmasıdır. İyi çalışmalar dileriz. - VezneCepte',
      'status': 'delivered',
      'created_at': daysAgo(2, hour: 10).toIso8601String(),
    });

    await txn.insert('sms_logs', {
      'contact_id': cAnadolu,
      'recipient_name': 'Anadolu Gurme Kafe & Restoran',
      'phone': '+905336884512',
      'campaign_type': 'overdue',
      'channel': 'api_netgsm',
      'message_body':
          'Sayın Anadolu Gurme Kafe & Restoran, cari hesabınızdaki gecikmiş bakiyenizi hatırlatmak isteriz. Ödeme yaptıysanız bu mesajı dikkate almayınız.',
      'status': 'delivered',
      'created_at': daysAgo(1, hour: 11).toIso8601String(),
    });

    await txn.insert('sms_logs', {
      'contact_id': cEge,
      'recipient_name': 'Ege Teknoloji Mağazacılık',
      'phone': '+905358901470',
      'campaign_type': 'bulk',
      'channel': 'api_netgsm',
      'message_body':
          'Sayın Ege Teknoloji Mağazacılık, yıl sonu elektronik aksesuar ve ofis grubu toplu alımlarında %15 ek iskonto fırsatımız başlamıştır! Ret: İYS',
      'status': 'delivered',
      'created_at': daysAgo(4, hour: 14).toIso8601String(),
    });
  }
}
