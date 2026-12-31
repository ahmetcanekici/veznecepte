import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../data/models/account_model.dart';
import '../../data/models/category_model.dart';
import '../../data/models/check_model.dart';
import '../../data/models/contact_model.dart';
import '../../data/models/invoice_model.dart';
import '../../data/models/product_model.dart';
import '../../data/models/report_models.dart';
import '../../data/models/sms_log_model.dart';
import '../../data/repositories/erp_repository.dart';
import '../l10n/app_strings.dart';
import '../security/app_role.dart';
import '../security/security_service.dart';
import '../subscription/subscription_service.dart';

final sharedPreferencesProvider = Provider<SharedPreferences>((ref) {
  throw UnimplementedError('sharedPreferencesProvider must be overridden');
});

final subscriptionGatewayProvider = Provider<SubscriptionGateway>((ref) {
  return StoreKitReadySubscriptionService();
});

class CompanyProfile {
  final String name;
  final String taxNo;
  final String phone;
  final String address;

  const CompanyProfile({
    this.name = 'VezneCepte Ticari İşletme',
    this.taxNo = '',
    this.phone = '',
    this.address = '',
  });
}

class AppSettingsState {
  final ThemeMode themeMode;
  final AppLanguage language;
  final UserRole activeRole;
  final bool isSessionUnlocked;
  final bool pinLockEnabled;
  final SubscriptionTier subscriptionTier;
  final BillingCycle billingCycle;
  final CompanyProfile companyProfile;

  const AppSettingsState({
    this.themeMode = ThemeMode.light,
    this.language = AppLanguage.tr,
    this.activeRole = UserRole.admin,
    this.isSessionUnlocked = false,
    this.pinLockEnabled = false,
    this.subscriptionTier = SubscriptionTier.business,
    this.billingCycle = BillingCycle.yearly,
    this.companyProfile = const CompanyProfile(),
  });

  AppSettingsState copyWith({
    ThemeMode? themeMode,
    AppLanguage? language,
    UserRole? activeRole,
    bool? isSessionUnlocked,
    bool? pinLockEnabled,
    SubscriptionTier? subscriptionTier,
    BillingCycle? billingCycle,
    CompanyProfile? companyProfile,
  }) {
    return AppSettingsState(
      themeMode: themeMode ?? this.themeMode,
      language: language ?? this.language,
      activeRole: activeRole ?? this.activeRole,
      isSessionUnlocked: isSessionUnlocked ?? this.isSessionUnlocked,
      pinLockEnabled: pinLockEnabled ?? this.pinLockEnabled,
      subscriptionTier: subscriptionTier ?? this.subscriptionTier,
      billingCycle: billingCycle ?? this.billingCycle,
      companyProfile: companyProfile ?? this.companyProfile,
    );
  }
}

class AppSettingsNotifier extends Notifier<AppSettingsState> {
  static const _kTheme = 'vc_theme_mode';
  static const _kLang = 'vc_language';
  static const _kRole = 'vc_active_role';
  static const _kPinEnabled = 'vc_pin_enabled';
  static const _kSubTier = 'vc_sub_tier';
  static const _kSubCycle = 'vc_sub_cycle';
  static const _kCompName = 'vc_company_name';
  static const _kCompTax = 'vc_company_tax';
  static const _kCompPhone = 'vc_company_phone';
  static const _kCompAddr = 'vc_company_addr';

  @override
  AppSettingsState build() {
    final prefs = ref.watch(sharedPreferencesProvider);
    final themeRaw = prefs.getString(_kTheme) ?? 'light';
    final langRaw = prefs.getString(_kLang) ?? 'tr';
    final roleRaw = prefs.getString(_kRole) ?? 'admin';
    final pinEnabled = prefs.getBool(_kPinEnabled) ?? false;
    final tierRaw = prefs.getString(_kSubTier) ?? 'business';
    final cycleRaw = prefs.getString(_kSubCycle) ?? 'yearly';

    final themeMode = switch (themeRaw) {
      'dark' => ThemeMode.dark,
      'system' => ThemeMode.system,
      _ => ThemeMode.light,
    };
    final language = langRaw == 'en' ? AppLanguage.en : AppLanguage.tr;
    final role = roleRaw == 'staff' ? UserRole.staff : UserRole.admin;
    final tier = switch (tierRaw) {
      'starter' => SubscriptionTier.business,
      'pro' => SubscriptionTier.business,
      _ => SubscriptionTier.business,
    };
    final cycle =
        cycleRaw == 'monthly' ? BillingCycle.monthly : BillingCycle.yearly;

    final company = CompanyProfile(
      name: prefs.getString(_kCompName) ?? 'VezneCepte Ticari İşletme',
      taxNo: prefs.getString(_kCompTax) ?? '',
      phone: prefs.getString(_kCompPhone) ?? '',
      address: prefs.getString(_kCompAddr) ?? '',
    );

    return AppSettingsState(
      themeMode: themeMode,
      language: language,
      activeRole: role,
      isSessionUnlocked: false,
      pinLockEnabled: pinEnabled,
      subscriptionTier: tier,
      billingCycle: cycle,
      companyProfile: company,
    );
  }

  SharedPreferences get _prefs => ref.read(sharedPreferencesProvider);

  Future<void> setThemeMode(ThemeMode mode) async {
    final str = switch (mode) {
      ThemeMode.dark => 'dark',
      ThemeMode.system => 'system',
      ThemeMode.light => 'light',
    };
    await _prefs.setString(_kTheme, str);
    state = state.copyWith(themeMode: mode);
  }

  Future<void> toggleLanguage() async {
    final next =
        state.language == AppLanguage.tr ? AppLanguage.en : AppLanguage.tr;
    await setLanguage(next);
  }

  Future<void> setLanguage(AppLanguage lang) async {
    await _prefs.setString(_kLang, lang.languageCode);
    state = state.copyWith(language: lang);
  }

  Future<void> enterRoleSession(UserRole role) async {
    await _prefs.setString(_kRole, role.name);
    state = state.copyWith(activeRole: role, isSessionUnlocked: true);
  }

  void lockOrReturnToRoleSelect() {
    state = state.copyWith(isSessionUnlocked: false);
  }

  int getRemainingPinLockoutSeconds() {
    return SecurityService.getRemainingLockoutSeconds(_prefs);
  }

  Future<PinVerifyResult> verifyAdminPinSecure(String input) {
    return SecurityService.verifyPin(_prefs, input);
  }

  Future<void> setPinLockEnabled(bool enabled) async {
    await SecurityService.ensureInitialized(_prefs);
    await _prefs.setBool(_kPinEnabled, enabled);
    state = state.copyWith(pinLockEnabled: enabled);
  }

  Future<void> updateAdminPin(String newPin) async {
    if (!RegExp(r'^\d{4}$').hasMatch(newPin.trim())) return;
    await SecurityService.setNewPin(_prefs, newPin.trim());
  }

  Future<void> updateCompanyProfile(CompanyProfile profile) async {
    await _prefs.setString(_kCompName, profile.name.trim());
    await _prefs.setString(_kCompTax, profile.taxNo.trim());
    await _prefs.setString(_kCompPhone, profile.phone.trim());
    await _prefs.setString(_kCompAddr, profile.address.trim());
    state = state.copyWith(companyProfile: profile);
  }

  Future<void> activateSubscription({
    required SubscriptionTier tier,
    required BillingCycle cycle,
  }) async {
    final gateway = ref.read(subscriptionGatewayProvider);
    final ok = await gateway.activatePlan(tier: tier, cycle: cycle);
    if (!ok) return;
    await _prefs.setString(_kSubTier, tier.name);
    await _prefs.setString(_kSubCycle, cycle.name);
    state = state.copyWith(subscriptionTier: tier, billingCycle: cycle);
  }

  Future<SubscriptionTier?> restorePurchases() async {
    final gateway = ref.read(subscriptionGatewayProvider);
    final restored = await gateway.restorePurchases();
    if (restored != null) {
      await _prefs.setString(_kSubTier, restored.name);
      state = state.copyWith(subscriptionTier: restored);
      return restored;
    }
    return state.subscriptionTier != SubscriptionTier.starter
        ? state.subscriptionTier
        : null;
  }
}

final appSettingsProvider =
    NotifierProvider<AppSettingsNotifier, AppSettingsState>(
  AppSettingsNotifier.new,
);

final stringsProvider = Provider<AppStrings>((ref) {
  final lang = ref.watch(appSettingsProvider.select((s) => s.language));
  return AppStrings(lang);
});

// -----------------------------------------------------------------------------
// REACTIVE DATA PROVIDERS (automatically refresh when dbRevisionProvider bumps)
// -----------------------------------------------------------------------------
final categoriesProvider = FutureProvider<List<CategoryModel>>((ref) async {
  ref.watch(dbRevisionProvider);
  return ref.watch(erpRepositoryProvider).getCategories();
});

final allProductsProvider = FutureProvider<List<ProductModel>>((ref) async {
  ref.watch(dbRevisionProvider);
  return ref.watch(erpRepositoryProvider).getProducts();
});

final allContactsProvider = FutureProvider<List<ContactModel>>((ref) async {
  ref.watch(dbRevisionProvider);
  return ref.watch(erpRepositoryProvider).getContacts();
});

final allAccountsProvider = FutureProvider<List<AccountModel>>((ref) async {
  ref.watch(dbRevisionProvider);
  return ref.watch(erpRepositoryProvider).getAccounts();
});

final allInvoicesProvider = FutureProvider<List<InvoiceModel>>((ref) async {
  ref.watch(dbRevisionProvider);
  return ref.watch(erpRepositoryProvider).getInvoices();
});

final allChecksProvider = FutureProvider<List<CheckNoteModel>>((ref) async {
  ref.watch(dbRevisionProvider);
  return ref.watch(erpRepositoryProvider).getChecks();
});

final smsLogsProvider = FutureProvider<List<SmsLogModel>>((ref) async {
  ref.watch(dbRevisionProvider);
  return ref.watch(erpRepositoryProvider).getSmsLogs();
});

final liveSchemaProvider = FutureProvider<List<SchemaTableInfo>>((ref) async {
  ref.watch(dbRevisionProvider);
  return ref.watch(erpRepositoryProvider).inspectLiveDatabaseSchema();
});

final dashboardSummaryProvider =
    FutureProvider.family<DashboardSummary, DashboardPeriod>(
  (ref, period) async {
    ref.watch(dbRevisionProvider);
    return ref.watch(erpRepositoryProvider).getDashboardSummary(period);
  },
);

final staffTodaySummaryProvider = FutureProvider<
    ({int count, double totalAmount, List<InvoiceModel> invoices})>((ref) async {
  ref.watch(dbRevisionProvider);
  return ref.watch(erpRepositoryProvider).getStaffTodaySalesSummary();
});
