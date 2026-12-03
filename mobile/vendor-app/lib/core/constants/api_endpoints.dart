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

  // Vendor Profile, Settings & KYC Vault
  static const String vendorProfile = '/vendor/profile';
  static const String vendorSettings = '/vendor/settings';
  static const String vendorSettingsSecurity = '/vendor/settings/security';
  static const String vendorSettingsNotifications =
      '/vendor/settings/notifications';
  static const String vendorDeliverySettings = '/vendor/delivery/settings';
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
  static String vendorOrderDetail(String id) => '/vendor/orders/$id';
  static String vendorOrderAccept(String id) => '/vendor/orders/$id/accept';
  static String vendorOrderReject(String id) => '/vendor/orders/$id/reject';
  static String vendorOrderStartPreparing(String id) =>
      '/vendor/orders/$id/start-preparing';
  static String vendorOrderPicking(String id) => '/vendor/orders/$id/picking';
  static String vendorOrderPacking(String id) => '/vendor/orders/$id/packing';
  static String vendorOrderReadyForPickup(String id) =>
      '/vendor/orders/$id/ready-for-pickup';
  static String vendorOrderPackingSlip(String id) =>
      '/vendor/orders/$id/packing-slip';
  static const String vendorProducts = '/vendor/products';
  static const String vendorSettlements = '/vendor/settlements';
  static const String vendorSettlementsSummary = '/vendor/settlements/summary';
  static String vendorSettlementDetail(String id) => '/vendor/settlements/$id';
  static const String vendorSettlementRequestPayout =
      '/vendor/settlements/request-payout';
  static const String vendorProfileBank = '/vendor/profile/bank';
  static const String vendorNotifications = '/vendor/notifications';

  // Unified Notifications, Preferences & Push Tokens (Phase 13)
  static const String notifications = '/notifications';
  static const String notificationsUnreadCount = '/notifications/unread-count';
  static const String notificationsDeviceToken = '/notifications/device-token';
  static const String notificationsPreferences = '/notifications/preferences';
  static const String notificationsMarkAllRead = '/notifications/mark-all-read';
  static const String notificationsClearRead = '/notifications/clear-read';
  static const String notificationsClearAll = '/notifications/clear-all';
  static String notificationDetail(String id) => '/notifications/$id';
  static String notificationMarkRead(String id) => '/notifications/$id/read';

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

  // Vendor Reports & Analytics (Phase 12)
  static const String reportsOverview = '/vendor/reports/overview';
  static const String reportsSales = '/vendor/reports/sales';
  static const String reportsProducts = '/vendor/reports/products';
  static const String reportsWarehouses = '/vendor/reports/warehouses';
  static const String reportsCancellationsRefunds =
      '/vendor/reports/cancellations-refunds';

  // Support Centre, Help & FAQs, and Remaining Website Modules (Phase 15)
  static const String faqs = '/faqs';
  static const String knowledgeHub = '/knowledge-hub';
  static const String vendorSupportTickets = '/vendor/support/tickets';
  static String vendorSupportTicketDetail(String id) =>
      '/vendor/support/tickets/$id';
  static String vendorSupportTicketMessages(String id) =>
      '/vendor/support/tickets/$id/messages';
  static const String vendorSupportAttachments = '/vendor/support/attachments';
  static const String vendorInvoices = '/vendor/invoices';
  static String vendorInvoiceDetail(String id) => '/vendor/invoices/$id';
  static String vendorInvoicePdf(String id) => '/vendor/invoices/$id/pdf';
  static const String vendorReturns = '/vendor/returns';
  static String vendorReturnDetail(String id) => '/vendor/returns/$id';
  static String vendorReturnStatus(String id) => '/vendor/returns/$id/status';
  static const String vendorPromotions = '/vendor/promotions';
  static String vendorPromotionStatus(String id) =>
      '/vendor/promotions/$id/status';
  static const String vendorNewLaunches = '/vendor/new-launches';
  static String vendorNewLaunchItem(String id) => '/vendor/new-launches/$id';
  static const String vendorCustomers = '/vendor/customers';
  static const String vendorReviews = '/vendor/reviews';
  static String vendorReviewReply(String id) => '/vendor/reviews/$id/reply';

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
