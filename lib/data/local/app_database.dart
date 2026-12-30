import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'seed_data.dart';

class AppDatabase {
  AppDatabase._();
  static final AppDatabase instance = AppDatabase._();

  static const String _dbName = 'veznecepte_erp.db';
  static const int _dbVersion = 1;
  static bool _desktopFfiInitialized = false;

  Database? _database;

  static void ensureDesktopFfiIfNeeded() {
    if (_desktopFfiInitialized) return;
    if (Platform.isWindows || Platform.isLinux || Platform.isMacOS) {
      sqfliteFfiInit();
      databaseFactory = databaseFactoryFfi;
    }
    _desktopFfiInitialized = true;
  }

  Future<Database> get database async {
    ensureDesktopFfiIfNeeded();
    if (_database != null && _database!.isOpen) {
      return _database!;
    }
    _database = await _initDatabase();
    return _database!;
  }

  Future<Database> _initDatabase() async {
    final dbPath = await getDatabasesPath();
    final fullPath = p.join(dbPath, _dbName);

    return openDatabase(
      fullPath,
      version: _dbVersion,
      onConfigure: (db) async {
        await db.execute('PRAGMA foreign_keys = ON');
      },
      onCreate: (db, version) async {
        await _createSchema(db);
        await db.transaction((txn) async {
          await SeedData.populate(txn);
        });
      },
    );
  }

  Future<void> _createSchema(DatabaseExecutor db) async {
    await db.execute('''
      CREATE TABLE categories (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        name TEXT NOT NULL,
        color_hex TEXT NOT NULL DEFAULT '#4F46E5',
        created_at TEXT NOT NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE products (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        category_id INTEGER,
        name TEXT NOT NULL,
        barcode TEXT NOT NULL UNIQUE,
        unit TEXT NOT NULL DEFAULT 'Adet',
        purchase_price REAL NOT NULL DEFAULT 0,
        sale_price REAL NOT NULL DEFAULT 0,
        vat_rate REAL NOT NULL DEFAULT 20,
        stock_quantity REAL NOT NULL DEFAULT 0,
        critical_stock REAL NOT NULL DEFAULT 5,
        is_active INTEGER NOT NULL DEFAULT 1,
        created_at TEXT NOT NULL,
        FOREIGN KEY (category_id) REFERENCES categories (id) ON DELETE SET NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE contacts (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        type TEXT NOT NULL DEFAULT 'customer',
        name TEXT NOT NULL,
        phone TEXT NOT NULL DEFAULT '',
        email TEXT NOT NULL DEFAULT '',
        tax_no TEXT NOT NULL DEFAULT '',
        address TEXT NOT NULL DEFAULT '',
        payment_term_days INTEGER NOT NULL DEFAULT 15,
        balance REAL NOT NULL DEFAULT 0,
        oldest_unpaid_due_date TEXT,
        kvkk_consent INTEGER NOT NULL DEFAULT 1,
        is_walk_in INTEGER NOT NULL DEFAULT 0,
        created_at TEXT NOT NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE accounts (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        type TEXT NOT NULL DEFAULT 'cash',
        name TEXT NOT NULL,
        bank_name TEXT NOT NULL DEFAULT '',
        iban TEXT NOT NULL DEFAULT '',
        currency TEXT NOT NULL DEFAULT 'TRY',
        balance REAL NOT NULL DEFAULT 0,
        is_default INTEGER NOT NULL DEFAULT 0,
        created_at TEXT NOT NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE invoices (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        invoice_no TEXT NOT NULL UNIQUE,
        type TEXT NOT NULL,
        contact_id INTEGER NOT NULL,
        subtotal REAL NOT NULL DEFAULT 0,
        discount_total REAL NOT NULL DEFAULT 0,
        vat_total REAL NOT NULL DEFAULT 0,
        grand_total REAL NOT NULL DEFAULT 0,
        paid_amount REAL NOT NULL DEFAULT 0,
        payment_method TEXT NOT NULL,
        due_date TEXT,
        notes TEXT NOT NULL DEFAULT '',
        created_by_role TEXT NOT NULL DEFAULT 'admin',
        created_at TEXT NOT NULL,
        FOREIGN KEY (contact_id) REFERENCES contacts (id) ON DELETE RESTRICT
      )
    ''');

    await db.execute('''
      CREATE TABLE invoice_items (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        invoice_id INTEGER NOT NULL,
        product_id INTEGER NOT NULL,
        product_name TEXT NOT NULL,
        barcode TEXT NOT NULL,
        unit TEXT NOT NULL DEFAULT 'Adet',
        quantity REAL NOT NULL,
        unit_cost REAL NOT NULL DEFAULT 0,
        unit_price REAL NOT NULL DEFAULT 0,
        discount_amount REAL NOT NULL DEFAULT 0,
        vat_rate REAL NOT NULL DEFAULT 20,
        vat_amount REAL NOT NULL DEFAULT 0,
        line_total REAL NOT NULL DEFAULT 0,
        FOREIGN KEY (invoice_id) REFERENCES invoices (id) ON DELETE CASCADE,
        FOREIGN KEY (product_id) REFERENCES products (id) ON DELETE RESTRICT
      )
    ''');

    await db.execute('''
      CREATE TABLE stock_movements (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        product_id INTEGER NOT NULL,
        invoice_id INTEGER,
        type TEXT NOT NULL,
        quantity_change REAL NOT NULL,
        previous_stock REAL NOT NULL,
        new_stock REAL NOT NULL,
        note TEXT NOT NULL DEFAULT '',
        created_at TEXT NOT NULL,
        FOREIGN KEY (product_id) REFERENCES products (id) ON DELETE CASCADE,
        FOREIGN KEY (invoice_id) REFERENCES invoices (id) ON DELETE SET NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE contact_transactions (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        contact_id INTEGER NOT NULL,
        invoice_id INTEGER,
        account_id INTEGER,
        type TEXT NOT NULL,
        amount REAL NOT NULL,
        balance_after REAL NOT NULL,
        due_date TEXT,
        description TEXT NOT NULL DEFAULT '',
        created_at TEXT NOT NULL,
        FOREIGN KEY (contact_id) REFERENCES contacts (id) ON DELETE CASCADE,
        FOREIGN KEY (invoice_id) REFERENCES invoices (id) ON DELETE SET NULL,
        FOREIGN KEY (account_id) REFERENCES accounts (id) ON DELETE SET NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE account_transactions (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        account_id INTEGER NOT NULL,
        related_account_id INTEGER,
        invoice_id INTEGER,
        contact_id INTEGER,
        type TEXT NOT NULL,
        direction TEXT NOT NULL,
        category TEXT NOT NULL DEFAULT 'Genel',
        amount REAL NOT NULL,
        description TEXT NOT NULL DEFAULT '',
        created_at TEXT NOT NULL,
        FOREIGN KEY (account_id) REFERENCES accounts (id) ON DELETE CASCADE,
        FOREIGN KEY (related_account_id) REFERENCES accounts (id) ON DELETE SET NULL,
        FOREIGN KEY (invoice_id) REFERENCES invoices (id) ON DELETE SET NULL,
        FOREIGN KEY (contact_id) REFERENCES contacts (id) ON DELETE SET NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE checks_notes (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        type TEXT NOT NULL,
        document_kind TEXT NOT NULL DEFAULT 'check',
        check_no TEXT NOT NULL,
        bank_name TEXT NOT NULL,
        contact_id INTEGER NOT NULL,
        settled_account_id INTEGER,
        amount REAL NOT NULL,
        issue_date TEXT NOT NULL,
        due_date TEXT NOT NULL,
        status TEXT NOT NULL DEFAULT 'portfolio',
        notes TEXT NOT NULL DEFAULT '',
        created_at TEXT NOT NULL,
        FOREIGN KEY (contact_id) REFERENCES contacts (id) ON DELETE RESTRICT,
        FOREIGN KEY (settled_account_id) REFERENCES accounts (id) ON DELETE SET NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE sms_logs (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        contact_id INTEGER,
        recipient_name TEXT NOT NULL,
        phone TEXT NOT NULL,
        campaign_type TEXT NOT NULL,
        channel TEXT NOT NULL,
        message_body TEXT NOT NULL,
        status TEXT NOT NULL DEFAULT 'delivered',
        created_at TEXT NOT NULL,
        FOREIGN KEY (contact_id) REFERENCES contacts (id) ON DELETE SET NULL
      )
    ''');

    await db.execute(
      'CREATE INDEX idx_products_barcode ON products (barcode)',
    );
    await db.execute(
      'CREATE INDEX idx_invoices_created_at ON invoices (created_at)',
    );
    await db.execute(
      'CREATE INDEX idx_invoices_contact ON invoices (contact_id)',
    );
    await db.execute(
      'CREATE INDEX idx_stock_movements_product ON stock_movements (product_id)',
    );
    await db.execute(
      'CREATE INDEX idx_account_tx_account ON account_transactions (account_id)',
    );
    await db.execute(
      'CREATE INDEX idx_contact_tx_contact ON contact_transactions (contact_id)',
    );
  }

  Future<void> _deleteAllRowsInOrder(DatabaseExecutor txn) async {
    await txn.delete('sms_logs');
    await txn.delete('checks_notes');
    await txn.delete('account_transactions');
    await txn.delete('contact_transactions');
    await txn.delete('stock_movements');
    await txn.delete('invoice_items');
    await txn.delete('invoices');
    await txn.delete('products');
    await txn.delete('categories');
    await txn.delete('contacts');
    await txn.delete('accounts');
    await txn.execute('DELETE FROM sqlite_sequence');
  }

  Future<void> resetAndReseedDemoData() async {
    final db = await database;
    await db.transaction((txn) async {
      await _deleteAllRowsInOrder(txn);
      await SeedData.populate(txn);
    });
  }

  /// Wipes all business records and leaves a clean, ready-to-use blank ledger (Apple Guideline 5.1.1).
  Future<void> wipeAllDataForFreshStart() async {
    final db = await database;
    final nowIso = DateTime.now().toIso8601String();
    await db.transaction((txn) async {
      await _deleteAllRowsInOrder(txn);
      await txn.insert('categories', {
        'name': 'Genel Ürünler',
        'color_hex': '#4F46E5',
        'created_at': nowIso,
      });
      await txn.insert('contacts', {
        'type': 'customer',
        'name': 'Perakende Müşteri',
        'phone': '',
        'email': '',
        'tax_no': '',
        'address': '',
        'payment_term_days': 0,
        'balance': 0.0,
        'kvkk_consent': 1,
        'is_walk_in': 1,
        'created_at': nowIso,
      });
      await txn.insert('accounts', {
        'type': 'cash',
        'name': 'Ana Kasa',
        'currency': 'TRY',
        'balance': 0.0,
        'is_default': 1,
        'created_at': nowIso,
      });
    });
  }
}
