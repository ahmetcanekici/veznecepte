enum SubscriptionTier {
  starter,
  pro,
  business;

  int get rank => switch (this) {
        SubscriptionTier.starter => 0,
        SubscriptionTier.pro => 1,
        SubscriptionTier.business => 2,
      };

  bool get isAtLeastPro => true;
  bool get isBusiness => true;

  int? get maxProducts => null;
  int? get maxContacts => null;
  int? get maxAccounts => null;

  // Feature Gates (v1.0: 100% Free Full Version — All Modules Unlocked)
  bool get canUseChecksModule => true;
  bool get canGeneratePdf => true;
  bool get canUseSmsAutomation => true;
  bool get canUseAdvancedCharts => true;
  bool get canExportCsv => true;
  bool get canManageMultiStaff => true;
  bool get canAddUnlimitedAccounts => true;
}

enum BillingCycle { monthly, yearly }

class SubscriptionOffering {
  final SubscriptionTier tier;
  final String storeProductIdMonthly;
  final String storeProductIdYearly;
  final double monthlyPriceTry;
  final double monthlyPriceUsd;

  const SubscriptionOffering({
    required this.tier,
    required this.storeProductIdMonthly,
    required this.storeProductIdYearly,
    required this.monthlyPriceTry,
    required this.monthlyPriceUsd,
  });

  /// Yearly billing applies a 20% discount (equivalent to 9.6x monthly or per-month -20%)
  double effectiveMonthlyTry(BillingCycle cycle) =>
      cycle == BillingCycle.yearly ? monthlyPriceTry * 0.8 : monthlyPriceTry;

  double yearlyTotalTry() => monthlyPriceTry * 12 * 0.8;

  double effectiveMonthlyUsd(BillingCycle cycle) =>
      cycle == BillingCycle.yearly ? monthlyPriceUsd * 0.8 : monthlyPriceUsd;

  double yearlyTotalUsd() => monthlyPriceUsd * 12 * 0.8;
}

/// Abstracted StoreKit 2 / RevenueCat Gateway ready for production IAP hookup.
abstract class SubscriptionGateway {
  Future<List<SubscriptionOffering>> fetchOfferings();

  Future<bool> activatePlan({
    required SubscriptionTier tier,
    required BillingCycle cycle,
    bool isDemoActivation = true,
  });

  Future<SubscriptionTier?> restorePurchases();
}

class StoreKitReadySubscriptionService implements SubscriptionGateway {
  static const List<SubscriptionOffering> catalog = [
    SubscriptionOffering(
      tier: SubscriptionTier.starter,
      storeProductIdMonthly: 'com.veznecepte.starter.free',
      storeProductIdYearly: 'com.veznecepte.starter.free',
      monthlyPriceTry: 0,
      monthlyPriceUsd: 0,
    ),
    SubscriptionOffering(
      tier: SubscriptionTier.pro,
      storeProductIdMonthly: 'com.veznecepte.pro.monthly',
      storeProductIdYearly: 'com.veznecepte.pro.yearly',
      monthlyPriceTry: 499,
      monthlyPriceUsd: 14.99,
    ),
    SubscriptionOffering(
      tier: SubscriptionTier.business,
      storeProductIdMonthly: 'com.veznecepte.business.monthly',
      storeProductIdYearly: 'com.veznecepte.business.yearly',
      monthlyPriceTry: 999,
      monthlyPriceUsd: 29.99,
    ),
  ];

  @override
  Future<List<SubscriptionOffering>> fetchOfferings() async {
    return catalog;
  }

  @override
  Future<bool> activatePlan({
    required SubscriptionTier tier,
    required BillingCycle cycle,
    bool isDemoActivation = true,
  }) async {
    // Ready for Purchases.purchasePackage(...) or InAppPurchase.instance.buyNonConsumable(...)
    await Future<void>.delayed(const Duration(milliseconds: 220));
    return true;
  }

  @override
  Future<SubscriptionTier?> restorePurchases() async {
    await Future<void>.delayed(const Duration(milliseconds: 250));
    return null;
  }
}
