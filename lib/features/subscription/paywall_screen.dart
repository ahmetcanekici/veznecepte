import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// Version 1.0 ships with 100% of commercial ERP & POS features unlocked for free.
/// All capacity and feature gates resolve to `true` without displaying any paywall.
class PaywallGate {
  PaywallGate._();

  static Future<bool> ensureProductCapacity(
    BuildContext context,
    WidgetRef ref,
  ) async =>
      true;

  static Future<bool> ensureContactCapacity(
    BuildContext context,
    WidgetRef ref,
  ) async =>
      true;

  static Future<bool> ensureProFeature(
    BuildContext context,
    WidgetRef ref, {
    required String featureNameTr,
    required String featureNameEn,
  }) async =>
      true;

  static Future<bool> ensureBusinessFeature(
    BuildContext context,
    WidgetRef ref, {
    required String featureNameTr,
    required String featureNameEn,
  }) async =>
      true;

  static Future<void> openPaywall(
    BuildContext context, {
    String? reasonBanner,
  }) async {}
}
