enum AppLanguage {
  tr('tr', 'TR', 'Türkçe'),
  en('en', 'US', 'English');

  final String languageCode;
  final String countryCode;
  final String displayName;
  const AppLanguage(this.languageCode, this.countryCode, this.displayName);

  bool get isTr => this == AppLanguage.tr;
}

class AppStrings {
  final AppLanguage lang;
  const AppStrings(this.lang);

  bool get isTr => lang == AppLanguage.tr;

  String trEn(String tr, String en) => isTr ? tr : en;

  // Brand & Roles
  String get appName => 'VezneCepte';
  String get appTagline => trEn(
        'Yeni Nesil Ticari ERP, Cari & Barkodlu POS',
        'Next-Gen Commercial ERP, Ledger & Barcode POS',
      );
  String get adminRoleTitle => trEn('Yönetici (Admin)', 'Administrator');
  String get adminRoleSubtitle => trEn(
        'Tam yetki: Finansal KPI, kâr/maliyet, kasa/banka, çek, SMS ve canlı ER şeması.',
        'Full access: Financial KPIs, profit/cost, cash/bank, checks, SMS & live ER schema.',
      );
  String get staffRoleTitle => trEn('Kasiyer / Personel', 'Cashier / Staff');
  String get staffRoleSubtitle => trEn(
        'Hızlı operasyon: Barkodlu POS, stok sayım, müşteri ekleme ve gün içi satış özeti.',
        'Fast operations: Barcode POS, stock count, add customer & intraday sales summary.',
      );
  String get staffSecurityNote => trEn(
        'Güvenlik Koruması Aktif: Alış fiyatları, net kâr, kasa/banka bakiyeleri ve silme yetkileri gizlidir.',
        'Security Guard Active: Purchase costs, net profit, vault balances & deletions are hidden.',
      );
  String get quickDemoLogin =>
      trEn('Hızlı Giriş & Rol Seçimi', 'Quick Access & Role Selection');
  String get enterPinTitle =>
      trEn('Yönetici Şifresi (PIN)', 'Administrator PIN');
  String get defaultPinHint => trEn(
        'Yönetici paneline devam etmek için 4 haneli şifrenizi girin.',
        'Enter your 4-digit Administrator PIN to continue.',
      );
  String get invalidPin =>
      trEn('Hatalı PIN kodu girdiniz!', 'Incorrect PIN entered!');
  String get switchRole => trEn('Rol Değiştir / Çıkış', 'Switch Role / Lock');

  // Navigation
  String get navDashboard => trEn('Özet', 'Overview');
  String get navInventory => trEn('Stok', 'Inventory');
  String get navPos => trEn('Hızlı POS', 'POS');
  String get navContacts => trEn('Cariler', 'Contacts');
  String get navHub => trEn('Modüller', 'Modules');
  String get navMySales => trEn('Gün İçi Satış', 'Today Sales');
  String get navSettings => trEn('Ayarlar', 'Settings');

  // Modules
  String get modInvoices => trEn('Faturalar', 'Invoices');
  String get modCashBank => trEn('Kasa & Banka', 'Cash & Bank');
  String get modChecks => trEn('Çek & Senet', 'Checks & Notes');
  String get modReports => trEn('Raporlar & Analitik', 'Reports & Analytics');
  String get modSms => trEn('SMS & Kampanya', 'SMS & Campaigns');
  String get modSchema =>
      trEn('Veritabanı Şeması (ER)', 'Live DB Schema (ER)');
  String get modSubscription =>
      trEn('Abonelik & Planlar', 'Subscription & Plans');

  // Common Actions
  String get save => trEn('Kaydet', 'Save');
  String get cancel => trEn('Vazgeç', 'Cancel');
  String get delete => trEn('Sil', 'Delete');
  String get edit => trEn('Düzenle', 'Edit');
  String get add => trEn('Ekle', 'Add');
  String get close => trEn('Kapat', 'Close');
  String get confirm => trEn('Onayla', 'Confirm');
  String get search => trEn('Ara...', 'Search...');
  String get all => trEn('Tümü', 'All');
  String get reset => trEn('Sıfırla', 'Reset');
  String get sharePdf => trEn('PDF Oluştur & Paylaş', 'Generate & Share PDF');
  String get exportCsv => trEn('CSV Dışa Aktar', 'Export CSV');

  // Periods
  String get daily => trEn('Günlük', 'Daily');
  String get weekly => trEn('Haftalık', 'Weekly');
  String get monthly => trEn('Aylık', 'Monthly');
  String get customRange => trEn('Özel Tarih', 'Custom Range');

  // Dashboard KPIs
  String get revenue => trEn('Toplam Ciro', 'Total Revenue');
  String get netProfit => trEn('Net Kâr', 'Net Profit');
  String get salesCount => trEn('Satış Adedi', 'Sales Count');
  String get receivables => trEn('Toplam Alacak', 'Receivables');
  String get payables => trEn('Toplam Borç', 'Payables');
  String get totalLiquidity => trEn('Kasa + Banka', 'Cash + Bank');
  String get trendChartTitle =>
      trEn('Ciro & Net Kâr Trendi', 'Revenue & Net Profit Trend');
  String get criticalStockAlerts =>
      trEn('Kritik Stok Uyarıları', 'Critical Stock Alerts');
  String get overdueReceivablesAlerts =>
      trEn('Vadesi Geçmiş Alacaklar', 'Overdue Receivables');

  // Theme & Language
  String get themeTitle => trEn('Görünüm Teması', 'Appearance Theme');
  String get themeLight => trEn('Açık (Light)', 'Light');
  String get themeDark => trEn('Koyu (Dark)', 'Dark');
  String get themeSystem => trEn('Sistem', 'System');
  String get languageTitle => trEn('Uygulama Dili', 'App Language');

  // Paywall
  String get paywallTitle =>
      trEn('İşletmenizi VezneCepte ile Büyütün', 'Scale Your Business with VezneCepte');
  String get starterPlan => trEn('Başlangıç (Ücretsiz)', 'Starter (Free)');
  String get proPlan => trEn('Pro Paket', 'Pro Plan');
  String get businessPlan => trEn('İşletme (Business)', 'Business Plan');
  String get billingMonthly => trEn('Aylık', 'Monthly');
  String get billingYearly => trEn('Yıllık (%20 İndirim)', 'Yearly (Save 20%)');
  String get activateDemoPlan =>
      trEn('Demo Olarak Planı Aktifleştir', 'Activate Plan as Demo');
  String get activePlanBadge => trEn('Aktif Plan', 'Current Plan');

  // Payment Methods & Statuses
  String paymentMethodLabel(String method) {
    return switch (method) {
      'cash' => trEn('Nakit (Kasa)', 'Cash'),
      'bank' => trEn('Kart / Havale (Banka)', 'Card / Bank'),
      'credit' => trEn('Veresiye (Açık Hesap)', 'On Credit (Ledger)'),
      'split' => trEn('Parçalı Ödeme', 'Split Payment'),
      _ => method,
    };
  }

  String invoiceTypeLabel(String type) {
    return switch (type) {
      'sale' => trEn('Satış Faturası', 'Sales Invoice'),
      'purchase' => trEn('Alış Faturası', 'Purchase Invoice'),
      'return_sale' => trEn('Satış İade Faturası', 'Sales Return'),
      _ => type,
    };
  }

  String checkStatusLabel(String status) {
    return switch (status) {
      'portfolio' => trEn('Portföyde', 'In Portfolio'),
      'in_collection' => trEn('Tahsilde', 'In Collection'),
      'paid' => trEn('Ödendi', 'Paid / Settled'),
      'endorsed' => trEn('Ciro Edildi', 'Endorsed'),
      'bounced' => trEn('Karşılıksız', 'Bounced'),
      _ => status,
    };
  }

  String stockMovementLabel(String type) {
    return switch (type) {
      'in' => trEn('Stok Girişi / Alım', 'Stock In / Purchase'),
      'sale' => trEn('Satış Çıkışı', 'Sale Out'),
      'return' => trEn('İade Girişi', 'Return In'),
      'count' => trEn('Sayım / Düzeltme', 'Stock Count'),
      _ => type,
    };
  }
}
