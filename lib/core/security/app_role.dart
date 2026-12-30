enum UserRole {
  admin,
  staff;

  bool get isAdmin => this == UserRole.admin;
  bool get isStaff => this == UserRole.staff;

  // Granular ERP Security Matrix
  bool get canViewPurchaseCostAndProfit => isAdmin;
  bool get canAccessCashAndBank => isAdmin;
  bool get canAccessChecks => isAdmin;
  bool get canAccessReports => isAdmin;
  bool get canAccessSmsAutomation => isAdmin;
  bool get canAccessDatabaseSchema => isAdmin;
  bool get canManageSubscription => isAdmin;
  bool get canDeleteRecords => isAdmin;
  bool get canCreatePurchaseInvoice => isAdmin;
}
