import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/providers/app_settings_provider.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/common_widgets.dart';
import '../checks/checks_screen.dart';
import '../contacts/contacts_screen.dart';
import '../dashboard/dashboard_screen.dart';
import '../finance/cash_bank_screen.dart';
import '../inventory/inventory_screen.dart';
import '../invoices/invoices_screen.dart';
import '../pos/pos_screen.dart';
import '../pos/staff_today_sales_screen.dart';
import '../reports/reports_screen.dart';
import '../schema/db_schema_screen.dart';
import '../settings/settings_screen.dart';
import '../sms/sms_automation_screen.dart';
import '../subscription/paywall_screen.dart';

class MainShellScreen extends ConsumerStatefulWidget {
  const MainShellScreen({super.key});

  @override
  ConsumerState<MainShellScreen> createState() => _MainShellScreenState();
}

class _MainShellScreenState extends ConsumerState<MainShellScreen> {
  int _selectedIndex = 0;

  void _setTab(int index) {
    HapticFeedback.selectionClick();
    setState(() => _selectedIndex = index);
  }

  @override
  Widget build(BuildContext context) {
    final settings = ref.watch(appSettingsProvider);
    final role = settings.activeRole;
    final s = ref.watch(stringsProvider);

    final pages = role.isAdmin
        ? <Widget>[
            DashboardScreen(onSelectShellTab: _setTab),
            const InventoryScreen(),
            const PosScreen(),
            const ContactsScreen(),
            const _AdminModulesHubScreen(),
          ]
        : <Widget>[
            const PosScreen(),
            const InventoryScreen(),
            const ContactsScreen(),
            const StaffTodaySalesScreen(),
            const SettingsScreen(),
          ];

    final safeIndex = _selectedIndex.clamp(0, pages.length - 1);

    final destinations = role.isAdmin
        ? <NavigationDestination>[
            NavigationDestination(
              icon: const Icon(Icons.space_dashboard_outlined),
              selectedIcon: const Icon(Icons.space_dashboard_rounded),
              label: s.navDashboard,
            ),
            NavigationDestination(
              icon: const Icon(Icons.inventory_2_outlined),
              selectedIcon: const Icon(Icons.inventory_2_rounded),
              label: s.navInventory,
            ),
            NavigationDestination(
              icon: const Icon(Icons.qr_code_scanner_rounded),
              selectedIcon: const Icon(Icons.qr_code_scanner_rounded),
              label: s.navPos,
            ),
            NavigationDestination(
              icon: const Icon(Icons.people_outline_rounded),
              selectedIcon: const Icon(Icons.people_rounded),
              label: s.navContacts,
            ),
            NavigationDestination(
              icon: const Icon(Icons.grid_view_outlined),
              selectedIcon: const Icon(Icons.grid_view_rounded),
              label: s.navHub,
            ),
          ]
        : <NavigationDestination>[
            NavigationDestination(
              icon: const Icon(Icons.qr_code_scanner_rounded),
              selectedIcon: const Icon(Icons.qr_code_scanner_rounded),
              label: s.navPos,
            ),
            NavigationDestination(
              icon: const Icon(Icons.inventory_2_outlined),
              selectedIcon: const Icon(Icons.inventory_2_rounded),
              label: s.navInventory,
            ),
            NavigationDestination(
              icon: const Icon(Icons.people_outline_rounded),
              selectedIcon: const Icon(Icons.people_rounded),
              label: s.trEn('Müşteriler', 'Customers'),
            ),
            NavigationDestination(
              icon: const Icon(Icons.receipt_long_outlined),
              selectedIcon: const Icon(Icons.receipt_long_rounded),
              label: s.navMySales,
            ),
            NavigationDestination(
              icon: const Icon(Icons.settings_outlined),
              selectedIcon: const Icon(Icons.settings_rounded),
              label: s.navSettings,
            ),
          ];

    return Scaffold(
      body: pages[safeIndex],
      bottomNavigationBar: NavigationBar(
        selectedIndex: safeIndex,
        onDestinationSelected: _setTab,
        destinations: destinations,
      ),
    );
  }
}

class _AdminModulesHubScreen extends ConsumerWidget {
  const _AdminModulesHubScreen();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(stringsProvider);
    final tier = ref.watch(appSettingsProvider).subscriptionTier;

    final items = <({
      String title,
      String subtitle,
      IconData icon,
      Color color,
      String? badge,
      Future<void> Function() onTap,
    })>[
      (
        title: s.modInvoices,
        subtitle: s.trEn(
          'Satış, alış, iade faturaları ve PDF paylaşım',
          'Sales, purchase, return invoices & PDF export',
        ),
        icon: Icons.receipt_long_rounded,
        color: AppColors.primary,
        badge: null,
        onTap: () async {
          await Navigator.of(context).push(
            MaterialPageRoute<void>(builder: (_) => const InvoicesScreen()),
          );
        },
      ),
      (
        title: s.modCashBank,
        subtitle: s.trEn(
          'Çoklu kasa, banka IBAN, gelir/gider ve virman',
          'Multi-cash, bank IBANs, income/expense & transfers',
        ),
        icon: Icons.account_balance_rounded,
        color: AppColors.emerald,
        badge: null,
        onTap: () async {
          await Navigator.of(context).push(
            MaterialPageRoute<void>(builder: (_) => const CashBankScreen()),
          );
        },
      ),
      (
        title: s.modChecks,
        subtitle: s.trEn(
          'Alınan/verilen çek & senet, otomatik kasa tahsilatı',
          'Received/issued checks & automatic settlement',
        ),
        icon: Icons.request_quote_rounded,
        color: AppColors.violet,
        badge: tier.canUseChecksModule ? null : 'PRO',
        onTap: () async {
          final ok = await PaywallGate.ensureProFeature(
            context,
            ref,
            featureNameTr: 'Çek & Senet Modülü',
            featureNameEn: 'Checks & Promissory Notes',
          );
          if (!ok || !context.mounted) return;
          await Navigator.of(context).push(
            MaterialPageRoute<void>(builder: (_) => const ChecksScreen()),
          );
        },
      ),
      (
        title: s.modReports,
        subtitle: s.trEn(
          'Kâr/zarar, KDV özeti, en çok satanlar & CSV çıktı',
          'P&L, VAT summary, top products & CSV export',
        ),
        icon: Icons.bar_chart_rounded,
        color: AppColors.secondary,
        badge: null,
        onTap: () async {
          await Navigator.of(context).push(
            MaterialPageRoute<void>(builder: (_) => const ReportsScreen()),
          );
        },
      ),
      (
        title: s.modSms,
        subtitle: s.trEn(
          'Vadesi geçmiş alacak hatırlatma & toplu SMS API',
          'Overdue payment reminders & bulk SMS API',
        ),
        icon: Icons.sms_rounded,
        color: AppColors.amber,
        badge: tier.canUseSmsAutomation ? null : 'PRO',
        onTap: () async {
          final ok = await PaywallGate.ensureProFeature(
            context,
            ref,
            featureNameTr: 'SMS & Kampanya Otomasyonu',
            featureNameEn: 'SMS & Campaign Automation',
          );
          if (!ok || !context.mounted) return;
          await Navigator.of(context).push(
            MaterialPageRoute<void>(
              builder: (_) => const SmsAutomationScreen(),
            ),
          );
        },
      ),
      (
        title: s.modSchema,
        subtitle: s.trEn(
          'Canlı SQLite ER diyagramı, PK/FK bağlantıları & DDL',
          'Live SQLite ER diagram, PK/FK curves & live rows',
        ),
        icon: Icons.account_tree_rounded,
        color: AppColors.rose,
        badge: 'LIVE SQL',
        onTap: () async {
          await Navigator.of(context).push(
            MaterialPageRoute<void>(builder: (_) => const DbSchemaScreen()),
          );
        },
      ),
      (
        title: s.modSubscription,
        subtitle: s.trEn(
          'Starter, Pro ve Business SaaS planları',
          'Starter, Pro & Business SaaS plans',
        ),
        icon: Icons.workspace_premium_rounded,
        color: AppColors.primaryDark,
        badge: tier.name.toUpperCase(),
        onTap: () async {
          await PaywallGate.openPaywall(context);
        },
      ),
      (
        title: s.navSettings,
        subtitle: s.trEn(
          'Tema, TR/EN dil, PIN kilidi, rol geçişi & veri sıfırlama',
          'Theme, TR/EN language, PIN lock, role switch & reset',
        ),
        icon: Icons.settings_rounded,
        color: AppColors.lightSubtext,
        badge: null,
        onTap: () async {
          await Navigator.of(context).push(
            MaterialPageRoute<void>(builder: (_) => const SettingsScreen()),
          );
        },
      ),
    ];

    return Scaffold(
      appBar: AppBar(
        title: Text(s.trEn('Tüm İş Modülleri', 'ERP Business Modules')),
        actions: [
          TextButton.icon(
            onPressed: () => ref
                .read(appSettingsProvider.notifier)
                .lockOrReturnToRoleSelect(),
            icon: const Icon(Icons.switch_account_rounded, size: 18),
            label: Text(s.trEn('Rol Seç', 'Roles')),
          ),
        ],
      ),
      body: ListView.separated(
        padding: const EdgeInsets.all(16),
        itemCount: items.length,
        separatorBuilder: (_, _) => const SizedBox(height: 10),
        itemBuilder: (ctx, idx) {
          final it = items[idx];
          return Card(
            clipBehavior: Clip.antiAlias,
            child: ListTile(
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 16,
                vertical: 6,
              ),
              onTap: it.onTap,
              leading: Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: it.color.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(it.icon, color: it.color, size: 23),
              ),
              title: Row(
                children: [
                  Expanded(
                    child: Text(
                      it.title,
                      style: const TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 14.8,
                      ),
                    ),
                  ),
                  if (it.badge != null)
                    StatusPill(label: it.badge!, color: it.color),
                ],
              ),
              subtitle: Padding(
                padding: const EdgeInsets.only(top: 3),
                child: Text(
                  it.subtitle,
                  style: const TextStyle(fontSize: 12.2),
                ),
              ),
              trailing: const Icon(Icons.chevron_right_rounded),
            ),
          );
        },
      ),
    );
  }
}
