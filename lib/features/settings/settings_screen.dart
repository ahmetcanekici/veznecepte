import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/l10n/app_strings.dart';
import '../../core/providers/app_settings_provider.dart';
import '../../core/security/app_role.dart';
import '../../core/subscription/subscription_service.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/common_widgets.dart';
import '../../core/widgets/legal_docs_sheet.dart';
import '../../data/repositories/erp_repository.dart';
import '../../data/services/csv_export_service.dart';
import '../schema/db_schema_screen.dart';
import '../subscription/paywall_screen.dart';

class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  Future<void> _handleRoleSwitch(
    BuildContext context,
    WidgetRef ref,
    UserRole targetRole,
  ) async {
    final current = ref.read(appSettingsProvider).activeRole;
    if (current == targetRole) return;

    if (targetRole.isAdmin) {
      final verified = await showAdminPinVerifyDialog(context, ref);
      if (!verified || !context.mounted) return;
    }

    // Pop any pushed sub-routes back to root shell cleanly before swapping role
    Navigator.of(context).popUntil((route) => route.isFirst);
    await ref.read(appSettingsProvider.notifier).enterRoleSession(targetRole);
  }

  void _handleReturnToWelcome(BuildContext context, WidgetRef ref) {
    Navigator.of(context).popUntil((route) => route.isFirst);
    ref.read(appSettingsProvider.notifier).lockOrReturnToRoleSelect();
  }

  Future<void> _showChangePinDialog(
    BuildContext context,
    WidgetRef ref,
  ) async {
    final verified = await showAdminPinVerifyDialog(context, ref);
    if (!verified || !context.mounted) return;

    final changed = await showDialog<bool>(
      context: context,
      builder: (_) => const _ChangePinDialog(),
    );
    if (changed == true && context.mounted) {
      final s = ref.read(stringsProvider);
      AppSnackBar.showSuccess(
        context,
        s.trEn(
          'Yönetici PIN kodu SHA-256 ile şifrelenerek güncellendi.',
          'Admin PIN updated with salted SHA-256 encryption.',
        ),
      );
    }
  }

  Future<void> _showCompanyProfileDialog(
    BuildContext context,
    WidgetRef ref,
  ) async {
    if (ref.read(appSettingsProvider).activeRole.isStaff) {
      final ok = await showAdminPinVerifyDialog(context, ref);
      if (!ok || !context.mounted) return;
    }
    final saved = await showDialog<bool>(
      context: context,
      builder: (_) => const _CompanyProfileDialog(),
    );
    if (saved == true && context.mounted) {
      final s = ref.read(stringsProvider);
      AppSnackBar.showSuccess(
        context,
        s.trEn(
          'Firma ve PDF fatura başlık bilgileri güncellendi.',
          'Company & PDF invoice header profile saved.',
        ),
      );
    }
  }

  Future<void> _handleExportJsonBackup(
    BuildContext context,
    WidgetRef ref,
  ) async {
    final s = ref.read(stringsProvider);
    final lang = ref.read(appSettingsProvider).language;
    if (ref.read(appSettingsProvider).activeRole.isStaff) {
      final ok = await showAdminPinVerifyDialog(context, ref);
      if (!ok || !context.mounted) return;
    }
    final payload =
        await ref.read(erpRepositoryProvider).exportDatabaseBackupMap();
    final exported = await CsvExportService.exportJsonBackup(
      payload: payload,
      lang: lang,
    );
    if (!context.mounted) return;
    AppSnackBar.showSuccess(
      context,
      s.trEn(
        'JSON veritabanı yedeği oluşturuldu: ${exported.filePath}',
        'JSON database backup exported: ${exported.filePath}',
      ),
    );
  }

  Future<void> _handleResetDemoData(
    BuildContext context,
    WidgetRef ref,
  ) async {
    final s = ref.read(stringsProvider);
    if (ref.read(appSettingsProvider).activeRole.isStaff) {
      final ok = await showAdminPinVerifyDialog(context, ref);
      if (!ok || !context.mounted) return;
    }

    final confirm = await showConfirmDeleteDialog(
      context,
      strings: s,
      confirmLabel: s.reset,
      title: s.trEn(
        'Demo Verilerini Sıfırla & Yeniden Yükle',
        'Reset & Reload Demo Data',
      ),
      message: s.trEn(
        'Mevcut kayıtlar silinecek ve 15 ürün, 9 cari (vadesi geçmiş alacaklılar dahil), kasa/banka, fatura, çek ve SMS başlangıç verileri yeniden yüklenecektir.',
        'All records will be reset to the initial rich demo dataset (15 products, 9 contacts, invoices, checks, accounts, and SMS logs).',
      ),
    );
    if (!confirm || !context.mounted) return;

    if (ref.read(appSettingsProvider).activeRole.isStaff) {
      await ref
          .read(appSettingsProvider.notifier)
          .enterRoleSession(UserRole.admin);
    }
    await ref.read(erpRepositoryProvider).resetDemoData();
    if (context.mounted) {
      AppSnackBar.showSuccess(
        context,
        s.trEn(
          'Demo verileri başarıyla sıfırlandı ve yeniden yüklendi!',
          'Demo dataset reset and reloaded!',
        ),
      );
    }
  }

  Future<void> _handleWipeAllDataClean(
    BuildContext context,
    WidgetRef ref,
  ) async {
    final s = ref.read(stringsProvider);
    final ok = await showAdminPinVerifyDialog(context, ref);
    if (!ok || !context.mounted) return;

    final confirm = await showConfirmDeleteDialog(
      context,
      strings: s,
      title: s.trEn(
        'Tüm Verileri Kalıcı Olarak Temizle',
        'Permanently Erase All Business Data',
      ),
      message: s.trEn(
        'Tüm ürünler, faturalar, cariler, çekler ve kasa hareketleri kalıcı olarak silinecek ve boş bir işletme defteri açılacaktır. Bu işlem geri alınamaz.',
        'All products, invoices, contacts, checks, and ledger movements will be permanently erased for a clean slate.',
      ),
    );
    if (!confirm || !context.mounted) return;

    if (ref.read(appSettingsProvider).activeRole.isStaff) {
      await ref
          .read(appSettingsProvider.notifier)
          .enterRoleSession(UserRole.admin);
    }
    await ref.read(erpRepositoryProvider).wipeAllUserData();
    if (context.mounted) {
      AppSnackBar.showSuccess(
        context,
        s.trEn(
          'Tüm veriler kalıcı olarak temizlendi. Sıfırdan başlayabilirsiniz.',
          'All records permanently erased. Ready for fresh business use.',
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(appSettingsProvider);
    final s = ref.watch(stringsProvider);
    final role = settings.activeRole;

    final tierTitle = switch (settings.subscriptionTier) {
      SubscriptionTier.starter => s.starterPlan,
      SubscriptionTier.pro => s.proPlan,
      SubscriptionTier.business => s.businessPlan,
    };

    return Scaffold(
      appBar: AppBar(title: Text(s.navSettings)),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          // Brand & Merchant Profile Card
          Card(
            child: ListTile(
              onTap: () => _showCompanyProfileDialog(context, ref),
              leading: const BrandLogoBox(size: 44, borderRadius: 12),
              title: Text(
                settings.companyProfile.name,
                style: const TextStyle(fontWeight: FontWeight.w800),
              ),
              subtitle: Text(
                s.trEn(
                  'PDF Fatura & Ekstre Firma Başlığını Düzenle',
                  'Edit Merchant Name & Tax Info for PDF Invoices',
                ),
                style: const TextStyle(fontSize: 12),
              ),
              trailing: const Icon(Icons.edit_outlined, size: 19),
            ),
          ),
          const SizedBox(height: 14),

          // Active Role & Security Switcher
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(
                        role.isAdmin
                            ? Icons.admin_panel_settings_rounded
                            : Icons.badge_outlined,
                        color: role.isAdmin
                            ? AppColors.primary
                            : AppColors.emerald,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          s.trEn(
                            'Aktif Rol & Panel Yönetimi',
                            'Active Role & Panel Access',
                          ),
                          style: const TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                      TextButton.icon(
                        onPressed: () => _handleReturnToWelcome(context, ref),
                        icon: const Icon(Icons.logout_rounded, size: 16),
                        label: Text(s.trEn('Giriş Ekranı', 'Welcome')),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  SegmentedButton<UserRole>(
                    segments: [
                      ButtonSegment(
                        value: UserRole.admin,
                        icon: const Icon(
                          Icons.admin_panel_settings_outlined,
                          size: 17,
                        ),
                        label: Text(s.adminRoleTitle),
                      ),
                      ButtonSegment(
                        value: UserRole.staff,
                        icon: const Icon(
                          Icons.point_of_sale_rounded,
                          size: 17,
                        ),
                        label: Text(s.staffRoleTitle),
                      ),
                    ],
                    selected: {role},
                    onSelectionChanged: (sel) =>
                        _handleRoleSwitch(context, ref, sel.first),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    role.isStaff ? s.staffSecurityNote : s.adminRoleSubtitle,
                    style: const TextStyle(
                      fontSize: 12,
                      color: AppColors.lightSubtext,
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 14),

          if (role.canManageSubscription) ...[
            Card(
              child: ListTile(
                onTap: () => PaywallGate.openPaywall(context),
                leading: const CircleAvatar(
                  backgroundColor: Color(0x1F4F46E5),
                  child: Icon(
                    Icons.workspace_premium_rounded,
                    color: AppColors.primary,
                  ),
                ),
                title: Text(
                  tierTitle,
                  style: const TextStyle(fontWeight: FontWeight.w800),
                ),
                subtitle: Text(
                  s.trEn(
                    'Paket limitlerini incelemek veya yükseltmek için dokunun',
                    'Tap to inspect plan limits or activate Pro / Business',
                  ),
                  style: const TextStyle(fontSize: 12),
                ),
                trailing: const Icon(Icons.chevron_right_rounded),
              ),
            ),
            const SizedBox(height: 14),
          ],

          // Theme & Language Card
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    s.themeTitle,
                    style: const TextStyle(
                      fontWeight: FontWeight.w800,
                      fontSize: 14.5,
                    ),
                  ),
                  const SizedBox(height: 10),
                  SegmentedButton<ThemeMode>(
                    segments: [
                      ButtonSegment(
                        value: ThemeMode.light,
                        icon: const Icon(Icons.light_mode_outlined, size: 16),
                        label: Text(s.themeLight),
                      ),
                      ButtonSegment(
                        value: ThemeMode.dark,
                        icon: const Icon(Icons.dark_mode_outlined, size: 16),
                        label: Text(s.themeDark),
                      ),
                      ButtonSegment(
                        value: ThemeMode.system,
                        icon: const Icon(
                          Icons.brightness_auto_outlined,
                          size: 16,
                        ),
                        label: Text(s.themeSystem),
                      ),
                    ],
                    selected: {settings.themeMode},
                    onSelectionChanged: (sel) {
                      HapticFeedback.selectionClick();
                      ref
                          .read(appSettingsProvider.notifier)
                          .setThemeMode(sel.first);
                    },
                  ),
                  const SizedBox(height: 16),
                  Text(
                    s.languageTitle,
                    style: const TextStyle(
                      fontWeight: FontWeight.w800,
                      fontSize: 14.5,
                    ),
                  ),
                  const SizedBox(height: 10),
                  SegmentedButton<AppLanguage>(
                    segments: const [
                      ButtonSegment(
                        value: AppLanguage.tr,
                        label: Text('Türkçe (TR)'),
                      ),
                      ButtonSegment(
                        value: AppLanguage.en,
                        label: Text('English (EN)'),
                      ),
                    ],
                    selected: {settings.language},
                    onSelectionChanged: (sel) {
                      HapticFeedback.selectionClick();
                      ref
                          .read(appSettingsProvider.notifier)
                          .setLanguage(sel.first);
                    },
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 14),

          // Security & PIN Settings
          Card(
            child: Column(
              children: [
                SwitchListTile.adaptive(
                  secondary: const Icon(
                    Icons.shield_outlined,
                    color: AppColors.primary,
                  ),
                  title: Text(
                    s.trEn(
                      'Açılışta Yönetici PIN Kilidi (SHA-256)',
                      'Require Admin PIN on Launch (SHA-256)',
                    ),
                    style: const TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 13.8,
                    ),
                  ),
                  subtitle: Text(
                    s.trEn(
                      'Tuzlu SHA-256 özetleme + 5 hatalı girişte 30 sn kilit koruması',
                      'Salted SHA-256 digest + 30s brute-force lockout protection',
                    ),
                    style: const TextStyle(fontSize: 11.5),
                  ),
                  value: settings.pinLockEnabled,
                  onChanged: (val) async {
                    if (!val) {
                      final ok = await showAdminPinVerifyDialog(context, ref);
                      if (!ok) return;
                    }
                    await ref
                        .read(appSettingsProvider.notifier)
                        .setPinLockEnabled(val);
                  },
                ),
                const Divider(height: 1),
                ListTile(
                  onTap: () => _showChangePinDialog(context, ref),
                  leading: const Icon(Icons.pin_outlined),
                  title: Text(
                    s.trEn(
                      'Yönetici PIN Kodunu Değiştir',
                      'Change 4-Digit Admin PIN',
                    ),
                    style: const TextStyle(
                      fontWeight: FontWeight.w600,
                      fontSize: 13.8,
                    ),
                  ),
                  trailing: const Icon(Icons.chevron_right_rounded),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),

          // Data Management, Backup, ER Schema & Reset
          Card(
            child: Column(
              children: [
                if (role.canAccessDatabaseSchema) ...[
                  ListTile(
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => const DbSchemaScreen(),
                      ),
                    ),
                    leading: const Icon(
                      Icons.account_tree_outlined,
                      color: AppColors.violet,
                    ),
                    title: Text(
                      s.modSchema,
                      style: const TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 14,
                      ),
                    ),
                    subtitle: Text(
                      s.trEn(
                        'sqlite_master & PRAGMA canlı tablo, PK/FK ve ER diyagramı',
                        'Live sqlite_master & PRAGMA tables, PK/FK badges & ER canvas',
                      ),
                      style: const TextStyle(fontSize: 11.8),
                    ),
                    trailing: const Icon(Icons.chevron_right_rounded),
                  ),
                  const Divider(height: 1),
                ],
                if (role.isAdmin) ...[
                  ListTile(
                    onTap: () => _handleExportJsonBackup(context, ref),
                    leading: const Icon(
                      Icons.backup_outlined,
                      color: AppColors.emerald,
                    ),
                    title: Text(
                      s.trEn(
                        'Veritabanı Yedeğini Dışa Aktar (JSON)',
                        'Export Full Database Backup (JSON)',
                      ),
                      style: const TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 13.8,
                      ),
                    ),
                    subtitle: Text(
                      s.trEn(
                        'Tüm tabloların anlık yedeğini cihaz dışına paylaşır',
                        'Exports a timestamped JSON snapshot of all 11 SQLite tables',
                      ),
                      style: const TextStyle(fontSize: 11.8),
                    ),
                    trailing: const Icon(Icons.ios_share_rounded, size: 18),
                  ),
                  const Divider(height: 1),
                ],
                ListTile(
                  onTap: () => _handleResetDemoData(context, ref),
                  leading: const Icon(
                    Icons.restart_alt_rounded,
                    color: AppColors.amber,
                  ),
                  title: Text(
                    s.trEn(
                      'Demo Verilerini Sıfırla / Yeniden Yükle',
                      'Reset / Reload Demo Seed Data',
                    ),
                    style: const TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 13.8,
                    ),
                  ),
                  subtitle: Text(
                    s.trEn(
                      'Örnek ürünleri, carileri, faturaları ve çekleri ilk haline döndürür',
                      'Restores initial sample products, contacts, invoices, and checks',
                    ),
                    style: const TextStyle(fontSize: 11.8),
                  ),
                ),
                const Divider(height: 1),
                ListTile(
                  onTap: () => _handleWipeAllDataClean(context, ref),
                  leading: const Icon(
                    Icons.delete_forever_outlined,
                    color: AppColors.rose,
                  ),
                  title: Text(
                    s.trEn(
                      'Tüm Verileri Kalıcı Olarak Temizle (Sıfırdan Başla)',
                      'Erase All Data Permanently (Fresh Start)',
                    ),
                    style: const TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 13.8,
                      color: AppColors.rose,
                    ),
                  ),
                  subtitle: Text(
                    s.trEn(
                      'Demo kayıtları silip boş bir ticari defter başlatır (PIN korumalı)',
                      'Permanently deletes all records for live merchant onboarding',
                    ),
                    style: const TextStyle(fontSize: 11.8),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),

          // Legal & App Store Information Card
          Card(
            child: Column(
              children: [
                ListTile(
                  onTap: () =>
                      showLegalDocumentSheet(context, isPrivacyPolicy: true),
                  leading: const Icon(Icons.privacy_tip_outlined),
                  title: Text(
                    s.trEn(
                      'Gizlilik Politikası & KVKK',
                      'Privacy Policy & Data Protection',
                    ),
                    style: const TextStyle(
                      fontWeight: FontWeight.w600,
                      fontSize: 13.8,
                    ),
                  ),
                  trailing: const Icon(Icons.chevron_right_rounded),
                ),
                const Divider(height: 1),
                ListTile(
                  onTap: () =>
                      showLegalDocumentSheet(context, isPrivacyPolicy: false),
                  leading: const Icon(Icons.gavel_rounded),
                  title: Text(
                    s.trEn(
                      'Kullanım Koşulları (EULA)',
                      'Terms of Use (Standard EULA)',
                    ),
                    style: const TextStyle(
                      fontWeight: FontWeight.w600,
                      fontSize: 13.8,
                    ),
                  ),
                  trailing: const Icon(Icons.chevron_right_rounded),
                ),
                const Divider(height: 1),
                ListTile(
                  dense: true,
                  leading: const Icon(Icons.verified_outlined, size: 19),
                  title: const Text(
                    'VezneCepte v1.0.0 (Build 1)',
                    style: TextStyle(fontWeight: FontWeight.w700, fontSize: 12.5),
                  ),
                  subtitle: Text(
                    s.trEn(
                      'SQLite Foreign Keys Aktif • SHA-256 Güvenlik • %100 Çevrimdışı Çalışır',
                      'SQLite Foreign Keys ON • SHA-256 Security • 100% Offline Ready',
                    ),
                    style: const TextStyle(fontSize: 11.2),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ChangePinDialog extends ConsumerStatefulWidget {
  const _ChangePinDialog();

  @override
  ConsumerState<_ChangePinDialog> createState() => _ChangePinDialogState();
}

class _ChangePinDialogState extends ConsumerState<_ChangePinDialog> {
  final TextEditingController _newPinCtrl = TextEditingController();
  String? _err;

  @override
  void dispose() {
    _newPinCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = ref.watch(stringsProvider);
    return AlertDialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      title: Text(s.trEn('Yeni 4 Haneli PIN Belirle', 'Set New 4-Digit PIN')),
      content: SingleChildScrollView(
        child: TextField(
          controller: _newPinCtrl,
          autofocus: true,
          obscureText: true,
          maxLength: 4,
          keyboardType: TextInputType.number,
          inputFormatters: [FilteringTextInputFormatter.digitsOnly],
          decoration: InputDecoration(
            labelText: s.trEn('Yeni PIN (4 rakam)', 'New PIN (4 digits)'),
            errorText: _err,
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(false),
          child: Text(s.cancel),
        ),
        FilledButton(
          onPressed: () async {
            final pin = _newPinCtrl.text.trim();
            if (pin.length != 4) {
              setState(
                () => _err = s.trEn('4 rakam giriniz', 'Enter 4 digits'),
              );
              return;
            }
            await ref.read(appSettingsProvider.notifier).updateAdminPin(pin);
            if (context.mounted) Navigator.of(context).pop(true);
          },
          child: Text(s.save),
        ),
      ],
    );
  }
}

class _CompanyProfileDialog extends ConsumerStatefulWidget {
  const _CompanyProfileDialog();

  @override
  ConsumerState<_CompanyProfileDialog> createState() =>
      _CompanyProfileDialogState();
}

class _CompanyProfileDialogState extends ConsumerState<_CompanyProfileDialog> {
  late final TextEditingController _nameCtrl;
  late final TextEditingController _taxCtrl;
  late final TextEditingController _phoneCtrl;
  late final TextEditingController _addrCtrl;

  @override
  void initState() {
    super.initState();
    final c = ref.read(appSettingsProvider).companyProfile;
    _nameCtrl = TextEditingController(text: c.name);
    _taxCtrl = TextEditingController(text: c.taxNo);
    _phoneCtrl = TextEditingController(text: c.phone);
    _addrCtrl = TextEditingController(text: c.address);
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _taxCtrl.dispose();
    _phoneCtrl.dispose();
    _addrCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = ref.watch(stringsProvider);
    return AlertDialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      title: Text(
        s.trEn('İşletme & Fatura Başlığı', 'Merchant & Invoice Header'),
      ),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: _nameCtrl,
              decoration: InputDecoration(
                labelText: s.trEn('Firma / İşletme Adı *', 'Business Name *'),
              ),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _taxCtrl,
              decoration: InputDecoration(
                labelText: s.trEn(
                  'Vergi Dairesi & VKN / TCKN',
                  'Tax Office & Tax ID',
                ),
              ),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _phoneCtrl,
              keyboardType: TextInputType.phone,
              decoration: InputDecoration(
                labelText: s.trEn('İşletme Telefonu', 'Business Phone'),
              ),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _addrCtrl,
              maxLines: 2,
              decoration: InputDecoration(
                labelText: s.trEn('İşletme Adresi', 'Business Address'),
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(false),
          child: Text(s.cancel),
        ),
        FilledButton(
          onPressed: () async {
            if (_nameCtrl.text.trim().isEmpty) return;
            await ref.read(appSettingsProvider.notifier).updateCompanyProfile(
                  CompanyProfile(
                    name: _nameCtrl.text.trim(),
                    taxNo: _taxCtrl.text.trim(),
                    phone: _phoneCtrl.text.trim(),
                    address: _addrCtrl.text.trim(),
                  ),
                );
            if (context.mounted) Navigator.of(context).pop(true);
          },
          child: Text(s.save),
        ),
      ],
    );
  }
}
