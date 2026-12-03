/// Canonical route paths and GoRouter route names aligned with Phase 0 architecture.
abstract final class RouteNames {
  // Lifecycle, First-Time Onboarding & Auth
  static const String splash = 'splash';
  static const String welcomeOnboarding = 'welcomeOnboarding';
  static const String login = 'login';
  static const String register = 'register';
  static const String forgotPassword = 'forgotPassword';

  // Account Status, KYC Verification & Post-Approval Onboarding
  static const String kycIntro = 'kycIntro';
  static const String kycWizard = 'kycWizard';
  static const String registrationReview = 'registrationReview';
  static const String applicationStatus = 'applicationStatus';
  static const String rejectionDetails = 'rejectionDetails';
  static const String accountRestricted = 'accountRestricted';
  static const String onboarding = 'onboarding';

  // Operational Vendor Modules (Phase 3+ implementations)
  static const String dashboard = 'dashboard';
  static const String products = 'products';
  static const String productCreate = 'productCreate';
  static const String productDetail = 'productDetail';
  static const String productEdit = 'productEdit';
  static const String inventory = 'inventory';
  static const String inventoryWarehouses = 'inventoryWarehouses';
  static const String inventoryMovements = 'inventoryMovements';
  static const String inventoryDetail = 'inventoryDetail';
  static const String warehouses = 'warehouses';
  static const String warehouseCreate = 'warehouseCreate';
  static const String warehouseDetail = 'warehouseDetail';
  static const String warehouseEdit = 'warehouseEdit';
  static const String orders = 'orders';
  static const String orderDetail = 'orderDetail';
  static const String orderPrepare = 'orderPrepare';
  static const String pricingOffers = 'pricingOffers';
  static const String newLaunches = 'newLaunches';
  static const String delivery = 'delivery';
  static const String returns = 'returns';
  static const String earnings = 'earnings';
  static const String settlementDetail = 'settlementDetail';
  static const String invoices = 'invoices';
  static const String reports = 'reports';
  static const String customers = 'customers';
  static const String notifications = 'notifications';
  static const String notificationPreferences = 'notificationPreferences';
  static const String notificationDetail = 'notificationDetail';
  static const String businessProfile = 'businessProfile';
  static const String businessProfileEdit = 'businessProfileEdit';
  static const String businessProfileKyc = 'businessProfileKyc';
  static const String settings = 'settings';
  static const String securitySettings = 'securitySettings';
  static const String support = 'support';
  static const String supportFaqs = 'supportFaqs';
  static const String supportCreateTicket = 'supportCreateTicket';
  static const String supportTicketDetail = 'supportTicketDetail';
}

abstract final class RoutePaths {
  static const String splash = '/splash';
  static const String welcomeOnboarding = '/welcome-onboarding';
  static const String login = '/login';
  static const String register = '/register';
  static const String forgotPassword = '/forgot-password';

  static const String kycIntro = '/kyc-intro';
  static const String kycWizard = '/kyc-wizard';
  static const String registrationReview = '/registration/review';
  static const String applicationStatus = '/application-status';
  static const String rejectionDetails = '/rejection-details';
  static const String accountRestricted = '/account-restricted';
  static const String onboarding = '/onboarding';

  static const String dashboard = '/dashboard';
  static const String products = '/products';
  static const String productCreate = '/products/new';
  static const String productDetail = '/products/:productId';
  static const String productEdit = '/products/:productId/edit';
  static const String inventory = '/inventory';
  static const String inventoryWarehouses = '/inventory/warehouses';
  static const String inventoryMovements = '/inventory/movements';
  static const String inventoryDetail = '/inventory/:productId';
  static const String warehouses = '/warehouses';
  static const String warehouseCreate = '/warehouses/new';
  static const String warehouseDetail = '/warehouses/:warehouseId';
  static const String warehouseEdit = '/warehouses/:warehouseId/edit';
  static const String orders = '/orders';
  static const String orderDetail = '/orders/:orderId';
  static const String orderPrepare = '/orders/:orderId/prepare';
  static const String pricingOffers = '/pricing-offers';
  static const String newLaunches = '/new-launches';
  static const String delivery = '/delivery';
  static const String returns = '/returns';
  static const String earnings = '/earnings';
  static const String settlementDetail = '/earnings/settlements/:settlementId';
  static const String invoices = '/invoices';
  static const String reports = '/reports';
  static const String customers = '/customers';
  static const String notifications = '/notifications';
  static const String notificationPreferences = '/notifications/preferences';
  static const String notificationDetail = '/notifications/:notificationId';
  static const String businessProfile = '/business-profile';
  static const String businessProfileEdit = '/business-profile/edit';
  static const String businessProfileKyc = '/business-profile/kyc';
  static const String settings = '/settings';
  static const String securitySettings = '/settings/security';
  static const String support = '/support';
  static const String supportFaqs = '/support/faqs';
  static const String supportCreateTicket = '/support/new';
  static const String supportTicketDetail = '/support/:ticketId';

  static const Set<String> publicAuthPaths = <String>{
    login,
    register,
    forgotPassword,
  };

  static const Set<String> kycFlowPaths = <String>{
    kycIntro,
    kycWizard,
    registrationReview,
  };

  static const Set<String> statusGatePaths = <String>{
    applicationStatus,
    rejectionDetails,
    accountRestricted,
  };
}
