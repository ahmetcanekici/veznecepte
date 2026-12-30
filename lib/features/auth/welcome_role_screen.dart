import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/providers/app_settings_provider.dart';
import '../../core/security/app_role.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/common_widgets.dart';

class WelcomeRoleScreen extends ConsumerWidget {
  const WelcomeRoleScreen({super.key});

  Future<void> _handleSelectRole(
    BuildContext context,
    WidgetRef ref,
    UserRole role,
  ) async {
    HapticFeedback.lightImpact();
    final settings = ref.read(appSettingsProvider);

    if (role.isAdmin && settings.pinLockEnabled) {
      final verified = await showAdminPinVerifyDialog(context, ref);
      if (!verified) return;
    }

    await ref.read(appSettingsProvider.notifier).enterRoleSession(role);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(appSettingsProvider);
    final s = ref.watch(stringsProvider);
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 520),
            child: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // Top Quick Controls: Theme & Language
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 5,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.primary.withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(
                              Icons.verified_rounded,
                              size: 14,
                              color: AppColors.primary,
                            ),
                            const SizedBox(width: 5),
                            Text(
                              'ERP • POS • FINTECH',
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w800,
                                color: isDark
                                    ? AppColors.primaryDark
                                    : AppColors.primary,
                                letterSpacing: 0.5,
                              ),
                            ),
                          ],
                        ),
                      ),
                      Row(
                        children: [
                          OutlinedButton.icon(
                            style: OutlinedButton.styleFrom(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 8,
                              ),
                              minimumSize: Size.zero,
                            ),
                            onPressed: () {
                              HapticFeedback.selectionClick();
                              ref
                                  .read(appSettingsProvider.notifier)
                                  .toggleLanguage();
                            },
                            icon: const Icon(Icons.translate_rounded, size: 16),
                            label: Text(
                              settings.language.languageCode.toUpperCase(),
                              style: const TextStyle(
                                fontWeight: FontWeight.w700,
                                fontSize: 12,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          IconButton.filledTonal(
                            tooltip: s.themeTitle,
                            onPressed: () {
                              HapticFeedback.selectionClick();
                              final next = settings.themeMode == ThemeMode.dark
                                  ? ThemeMode.light
                                  : ThemeMode.dark;
                              ref
                                  .read(appSettingsProvider.notifier)
                                  .setThemeMode(next);
                            },
                            icon: Icon(
                              isDark
                                  ? Icons.light_mode_rounded
                                  : Icons.dark_mode_rounded,
                              size: 19,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                  const SizedBox(height: 28),

                  // Brand Hero with Official Generated VezneCepte App Icon
                  Row(
                    children: [
                      const BrandLogoBox(size: 60, borderRadius: 16),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              s.appName,
                              style: const TextStyle(
                                fontSize: 27,
                                fontWeight: FontWeight.w900,
                                letterSpacing: -0.7,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              s.appTagline,
                              style: TextStyle(
                                fontSize: 13,
                                color: isDark
                                    ? AppColors.darkSubtext
                                    : AppColors.lightSubtext,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 28),

                  Text(
                    s.quickDemoLogin,
                    style: const TextStyle(
                      fontSize: 14.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 12),

                  // 1. ADMIN PANEL CARD
                  _RoleSelectionCard(
                    title: s.adminRoleTitle,
                    subtitle: s.adminRoleSubtitle,
                    badgeText: settings.pinLockEnabled
                        ? s.trEn('PIN Korumalı (1234)', 'PIN Locked (1234)')
                        : s.trEn('Tam Yetki • Tek Tık', 'Full Access • 1-Tap'),
                    accentColor: AppColors.primary,
                    icon: Icons.admin_panel_settings_rounded,
                    highlights: [
                      s.trEn('Finansal KPI & Grafik', 'Financial KPIs & Charts'),
                      s.trEn('Kasa, Banka & Çek', 'Cash, Bank & Checks'),
                      s.trEn('PDF Fatura & SMS', 'PDF Invoice & SMS'),
                      s.trEn('Canlı ER Şeması', 'Live ER Schema'),
                    ],
                    onTap: () => _handleSelectRole(context, ref, UserRole.admin),
                  ),
                  const SizedBox(height: 14),

                  // 2. STAFF / CASHIER PANEL CARD
                  _RoleSelectionCard(
                    title: s.staffRoleTitle,
                    subtitle: s.staffRoleSubtitle,
                    badgeText: s.trEn(
                      'Kısıtlı Güvenli Mod',
                      'Restricted Safe Mode',
                    ),
                    accentColor: AppColors.emerald,
                    icon: Icons.qr_code_scanner_rounded,
                    highlights: [
                      s.trEn('Barkodlu Hızlı POS', 'Fast Barcode POS'),
                      s.trEn('Stok & Mal Sayım', 'Stock & Counting'),
                      s.trEn('Müşteri Kaydı', 'Add Customers'),
                      s.trEn('Maliyet & Kâr Gizli', 'Costs & Profit Hidden'),
                    ],
                    onTap: () => _handleSelectRole(context, ref, UserRole.staff),
                  ),
                  const SizedBox(height: 18),

                  // Optional PIN Lock Quick Switch right on Welcome Screen
                  Card(
                    child: SwitchListTile.adaptive(
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 2,
                      ),
                      secondary: const Icon(
                        Icons.pin_outlined,
                        color: AppColors.primary,
                      ),
                      title: Text(
                        s.trEn(
                          'Yönetici Girişinde 4 Haneli PIN İste',
                          'Require 4-Digit PIN for Admin Login',
                        ),
                        style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      subtitle: Text(
                        s.defaultPinHint,
                        style: const TextStyle(fontSize: 11.5),
                      ),
                      value: settings.pinLockEnabled,
                      onChanged: (val) async {
                        if (!val && settings.pinLockEnabled) {
                          final ok = await showAdminPinVerifyDialog(
                            context,
                            ref,
                          );
                          if (!ok) return;
                        }
                        await ref
                            .read(appSettingsProvider.notifier)
                            .setPinLockEnabled(val);
                      },
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _RoleSelectionCard extends StatelessWidget {
  final String title;
  final String subtitle;
  final String badgeText;
  final Color accentColor;
  final IconData icon;
  final List<String> highlights;
  final VoidCallback onTap;

  const _RoleSelectionCard({
    required this.title,
    required this.subtitle,
    required this.badgeText,
    required this.accentColor,
    required this.icon,
    required this.highlights,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Card(
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: BorderSide(
          color: accentColor.withValues(alpha: isDark ? 0.45 : 0.3),
          width: 1.3,
        ),
      ),
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(11),
                    decoration: BoxDecoration(
                      color: accentColor.withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(13),
                    ),
                    child: Icon(icon, color: accentColor, size: 24),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          title,
                          style: const TextStyle(
                            fontSize: 16.5,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(height: 3),
                        StatusPill(label: badgeText, color: accentColor),
                      ],
                    ),
                  ),
                  Icon(
                    Icons.arrow_forward_ios_rounded,
                    size: 17,
                    color: accentColor,
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Text(
                subtitle,
                style: TextStyle(
                  fontSize: 12.8,
                  height: 1.35,
                  color: isDark
                      ? AppColors.darkSubtext
                      : AppColors.lightSubtext,
                ),
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: highlights
                    .map(
                      (h) => Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 9,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: isDark
                              ? AppColors.darkElevated
                              : AppColors.lightBg,
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          h,
                          style: const TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    )
                    .toList(),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
