/// Backend API route constants verified against `services/backend/api` and `apps/vendor-web`.
abstract final class ApiEndpoints {
  // Health & Platform
  static const String health = '/health';

  // Vendor Authentication & Session
  static const String authSendOtp = '/vendor/auth/send-otp';
  static const String authVerifyOtp = '/vendor/auth/verify-otp';
  static const String authLogin = '/vendor/auth/login';
  static const String authLoginOtp = '/vendor/auth/login-otp';
  static const String authRefresh = '/vendor/auth/refresh';
  static const String authLogout = '/vendor/auth/logout';
  static const String authMe = '/vendor/auth/me';
  static const String authForgotPasswordSendOtp =
      '/vendor/auth/forgot-password/send-otp';
  static const String authForgotPasswordReset =
      '/vendor/auth/forgot-password/reset';

  // Vendor Registration & Location Lookup
  static const String registrationStep1 = '/vendor/registration/step1';
  static const String registrationSaveDraft = '/vendor/registration/save-draft';
  static const String registrationSubmit = '/vendor/registration/submit';
  static const String registrationStatus = '/vendor/registration/status';
  static const String registrationResubmit = '/vendor/registration/resubmit';
  static const String registrationUploadLogo =
      '/vendor/registration/upload-logo';
  static const String registrationUploadDoc =
      '/vendor/registration/upload-doc-file';
  static String pincodeLookup(String pincode) =>
      '/vendor/pincode-lookup/$pincode';

  // Vendor Profile & KYC Vault
  static const String kycDocuments = '/vendor/kyc-documents';
  static String kycDocumentFile(String docId) =>
      '/vendor/kyc-documents/$docId/file';
  static String kycDocumentHistory(String docId) =>
      '/vendor/kyc-documents/$docId/history';
  static const String profileUploadLogo = '/vendor/profile/upload-logo';
  static const String profileReplaceKycDoc =
      '/vendor/profile/kyc-documents/replace';

  // Vendor Dashboard, Analytics & Feed Summaries (Phase 5)
  static const String dashboardMetrics = '/vendor/dashboard/metrics';
  static const String dashboardCharts = '/vendor/dashboard/charts';
  static const String analyticsOverview = '/vendor/analytics/overview';
  static const String analyticsBucketDetails =
      '/vendor/analytics/bucket-details';
  static const String analyticsBrands = '/vendor/analytics/brands';
  static const String vendorOrders = '/vendor/orders';
  static const String vendorProducts = '/vendor/products';
  static const String vendorSettlements = '/vendor/settlements';
  static const String vendorNotifications = '/vendor/notifications';

  // Vendor Products, Taxonomy & Images (Phase 6)
  static const String vendorTaxonomy = '/vendor/taxonomy';
  static String vendorTaxonomyFields(String childCategoryId) =>
      '/vendor/taxonomy/fields/$childCategoryId';
  static const String productUploadImage = '/vendor/products/upload-image';
  static String vendorProductDetail(String id) => '/vendor/products/$id';
  static String vendorProductBulkPricing(String id) =>
      '/vendor/products/$id/bulk-pricing';
  static String vendorProductVariants(String id) =>
      '/vendor/products/$id/variants';

  // Vendor Inventory, Warehouse Stock & Movements (Phase 7)
  static const String vendorInventory = '/vendor/inventory';
  static const String vendorInventoryAdjust = '/vendor/inventory/adjust';
  static const String vendorInventoryMovements = '/vendor/inventory/movements';
  static const String vendorWarehouses = '/vendor/warehouses';
  static String vendorWarehouseDetail(String id) => '/vendor/warehouses/$id';

  /// Auth endpoints where 401 should NOT trigger automatic token refresh.
  static const List<String> nonRefreshableAuthPaths = <String>[
    authLogin,
    authLoginOtp,
    authSendOtp,
    authVerifyOtp,
    authRefresh,
    authForgotPasswordSendOtp,
    authForgotPasswordReset,
    registrationStep1,
  ];
}
