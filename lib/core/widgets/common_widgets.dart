import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../l10n/app_strings.dart';
import '../providers/app_settings_provider.dart';
import '../theme/app_theme.dart';

class BrandLogoBox extends StatelessWidget {
  final double size;
  final double borderRadius;

  const BrandLogoBox({
    super.key,
    this.size = 48,
    this.borderRadius = 14,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(borderRadius),
        boxShadow: [
          BoxShadow(
            color: AppColors.primary.withValues(alpha: 0.25),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(borderRadius),
        child: Image.asset(
          'assets/images/app_icon.png',
          width: size,
          height: size,
          fit: BoxFit.cover,
          errorBuilder: (_, _, _) => Container(
            color: AppColors.primary,
            child: Icon(
              Icons.point_of_sale_rounded,
              color: Colors.white,
              size: size * 0.55,
            ),
          ),
        ),
      ),
    );
  }
}

class AppSnackBar {
  AppSnackBar._();

  static void showSuccess(BuildContext context, String message) {
    HapticFeedback.lightImpact();
    _show(context, message, AppColors.emeraldDark, Icons.check_circle_rounded);
  }

  static void showError(BuildContext context, String message) {
    HapticFeedback.mediumImpact();
    _show(context, message, AppColors.rose, Icons.error_outline_rounded);
  }

  static void showInfo(BuildContext context, String message) {
    HapticFeedback.selectionClick();
    _show(context, message, AppColors.primary, Icons.info_outline_rounded);
  }

  static void _show(
    BuildContext context,
    String message,
    Color bg,
    IconData icon,
  ) {
    if (!context.mounted) return;
    final messenger = ScaffoldMessenger.maybeOf(context);
    if (messenger == null) return;
    messenger.hideCurrentSnackBar();
    messenger.showSnackBar(
      SnackBar(
        backgroundColor: bg,
        duration: const Duration(seconds: 3),
        content: Row(
          children: [
            Icon(icon, color: Colors.white, size: 20),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                message,
                style: const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.w600,
                  fontSize: 13.5,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class FintechKpiCard extends StatelessWidget {
  final String title;
  final String value;
  final String? subtitle;
  final IconData icon;
  final Color accentColor;
  final VoidCallback? onTap;

  const FintechKpiCard({
    super.key,
    required this.title,
    required this.value,
    this.subtitle,
    required this.icon,
    required this.accentColor,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(11),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(6),
                    decoration: BoxDecoration(
                      color: accentColor.withValues(alpha: isDark ? 0.2 : 0.12),
                      borderRadius: BorderRadius.circular(9),
                    ),
                    child: Icon(icon, size: 16, color: accentColor),
                  ),
                  const SizedBox(width: 7),
                  Expanded(
                    child: Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w600,
                        color: isDark
                            ? AppColors.darkSubtext
                            : AppColors.lightSubtext,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              Flexible(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(
                    value,
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -0.4,
                      fontFeatures: [FontFeature.tabularFigures()],
                    ),
                  ),
                ),
              ),
              if (subtitle != null && subtitle!.isNotEmpty) ...[
                const SizedBox(height: 2),
                Text(
                  subtitle!,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w500,
                    color: accentColor,
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class EmptyStateView extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final String? actionLabel;
  final VoidCallback? onAction;

  const EmptyStateView({
    super.key,
    required this.icon,
    required this.title,
    required this.subtitle,
    this.actionLabel,
    this.onAction,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 68,
              height: 68,
              decoration: BoxDecoration(
                color: AppColors.primary.withValues(alpha: isDark ? 0.18 : 0.1),
                shape: BoxShape.circle,
              ),
              child: Icon(icon, size: 32, color: AppColors.primary),
            ),
            const SizedBox(height: 16),
            Text(
              title,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 16.5,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              subtitle,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 13,
                height: 1.4,
                color: isDark ? AppColors.darkSubtext : AppColors.lightSubtext,
              ),
            ),
            if (actionLabel != null && onAction != null) ...[
              const SizedBox(height: 18),
              FilledButton.icon(
                onPressed: onAction,
                icon: const Icon(Icons.add_rounded, size: 18),
                label: Text(actionLabel!),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class StatusPill extends StatelessWidget {
  final String label;
  final Color color;
  final IconData? icon;

  const StatusPill({
    super.key,
    required this.label,
    required this.color,
    this.icon,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: isDark ? 0.22 : 0.12),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: color.withValues(alpha: isDark ? 0.45 : 0.28),
          width: 0.8,
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 12, color: color),
            const SizedBox(width: 4),
          ],
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w700,
                color: color,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

Future<bool> showConfirmDeleteDialog(
  BuildContext context, {
  required AppStrings strings,
  required String title,
  required String message,
  String? confirmLabel,
}) async {
  HapticFeedback.mediumImpact();
  final res = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      title: Row(
        children: [
          const Icon(Icons.warning_amber_rounded, color: AppColors.rose),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              title,
              style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
            ),
          ),
        ],
      ),
      content: SingleChildScrollView(child: Text(message)),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(ctx).pop(false),
          child: Text(strings.cancel),
        ),
        FilledButton(
          style: FilledButton.styleFrom(backgroundColor: AppColors.rose),
          onPressed: () => Navigator.of(ctx).pop(true),
          child: Text(confirmLabel ?? strings.delete),
        ),
      ],
    ),
  );
  return res ?? false;
}

Future<bool> showAdminPinVerifyDialog(
  BuildContext context,
  WidgetRef ref,
) async {
  final ok = await showDialog<bool>(
    context: context,
    builder: (_) => const _AdminPinVerifyDialog(),
  );
  return ok ?? false;
}

class _AdminPinVerifyDialog extends ConsumerStatefulWidget {
  const _AdminPinVerifyDialog();

  @override
  ConsumerState<_AdminPinVerifyDialog> createState() =>
      _AdminPinVerifyDialogState();
}

class _AdminPinVerifyDialogState extends ConsumerState<_AdminPinVerifyDialog> {
  final TextEditingController _pinCtrl = TextEditingController();
  String? _errorMsg;
  int _lockoutSec = 0;
  Timer? _cooldownTimer;
  bool _verifying = false;

  @override
  void initState() {
    super.initState();
    _refreshLockoutState();
  }

  void _refreshLockoutState() {
    final sec = ref
        .read(appSettingsProvider.notifier)
        .getRemainingPinLockoutSeconds();
    if (sec > 0) {
      _startLockoutTimer(sec);
    }
  }

  void _startLockoutTimer(int seconds) {
    _cooldownTimer?.cancel();
    setState(() => _lockoutSec = seconds);
    _cooldownTimer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (!mounted) {
        t.cancel();
        return;
      }
      if (_lockoutSec <= 1) {
        t.cancel();
        setState(() {
          _lockoutSec = 0;
          _errorMsg = null;
        });
      } else {
        setState(() => _lockoutSec--);
      }
    });
  }

  @override
  void dispose() {
    _cooldownTimer?.cancel();
    _pinCtrl.dispose();
    super.dispose();
  }

  Future<void> _verify() async {
    if (_verifying || _lockoutSec > 0) return;
    setState(() => _verifying = true);
    final s = ref.read(stringsProvider);
    final res = await ref
        .read(appSettingsProvider.notifier)
        .verifyAdminPinSecure(_pinCtrl.text);

    if (!mounted) return;
    setState(() => _verifying = false);

    if (res.isValid) {
      Navigator.of(context).pop(true);
      return;
    }

    HapticFeedback.heavyImpact();
    _pinCtrl.clear();
    if (res.isLockedOut) {
      _startLockoutTimer(res.remainingLockSeconds);
      setState(() {
        _errorMsg = s.trEn(
          'Çok fazla hatalı deneme! ${res.remainingLockSeconds} sn kilitlendi.',
          'Too many failed attempts! Locked for ${res.remainingLockSeconds}s.',
        );
      });
    } else {
      setState(() {
        _errorMsg = s.trEn(
          '${s.invalidPin} (Kalan hak: ${res.remainingAttempts})',
          '${s.invalidPin} (${res.remainingAttempts} attempts left)',
        );
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final strings = ref.watch(stringsProvider);

    return AlertDialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      title: Row(
        children: [
          const Icon(Icons.lock_outline_rounded, color: AppColors.primary),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              strings.enterPinTitle,
              style: const TextStyle(
                fontSize: 16.5,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              strings.defaultPinHint,
              style: const TextStyle(
                fontSize: 12.5,
                color: AppColors.lightSubtext,
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _pinCtrl,
              autofocus: true,
              enabled: _lockoutSec == 0,
              obscureText: true,
              maxLength: 4,
              keyboardType: TextInputType.number,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
              decoration: InputDecoration(
                labelText: _lockoutSec > 0
                    ? strings.trEn(
                        'Güvenlik Kilidi ($_lockoutSec sn)',
                        'Security Cooldown (${_lockoutSec}s)',
                      )
                    : 'PIN (SHA-256)',
                counterText: '',
                errorText: _errorMsg,
                prefixIcon: const Icon(Icons.shield_outlined),
              ),
              onSubmitted: (_) => _verify(),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(false),
          child: Text(strings.cancel),
        ),
        FilledButton(
          onPressed: _lockoutSec > 0 || _verifying ? null : _verify,
          child: Text(strings.confirm),
        ),
      ],
    );
  }
}
