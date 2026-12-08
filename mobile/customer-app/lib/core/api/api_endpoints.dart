/// Verified NestJS backend API endpoint routes (`/api/v1/*`) audited in Phase 0.
class ApiEndpoints {
  ApiEndpoints._();

  // Health & Storefront Config
  static const String health = '/health';
  static const String storeConfig = '/config/store';
  static const String storefrontConfig = '/storefront/config';
  static const String storefrontContent = '/content/storefront';

  // Customer Auth (OTP & Session)
  static const String requestOtp = '/auth/request-otp';
  static const String verifyOtp = '/auth/verify-otp';
  static const String refreshToken = '/auth/refresh';
  static const String session = '/auth/session';
  static const String logout = '/auth/logout';

  // Customer Profile, Addresses, Wishlist & Phone Change
  static const String customerProfile = '/customer/profile';
  static const String customerProfileAvatar = '/customer/profile/avatar';
  static const String customerAddresses = '/customer/addresses';
  static String customerAddressById(String id) =>
      '/customer/addresses/${Uri.encodeComponent(id)}';
  static String customerAddressDefault(String id) =>
      '/customer/addresses/${Uri.encodeComponent(id)}/default';
  static const String wishlist = '/customer/wishlist';
  static const String wishlistMerge = '/customer/wishlist/merge';
  static const String wishlistToggle = '/customer/wishlist/toggle';
  static const String wishlistItems = '/customer/wishlist/items';
  static String wishlistItemById(String productId) =>
      '/customer/wishlist/items/${Uri.encodeComponent(productId)}';
  static const String wishlistMoveToCart = '/customer/wishlist/move-to-cart';
  static const String phoneChangeInitiate = '/customer/phone-change/initiate';
  static const String phoneChangeVerifyOld =
      '/customer/phone-change/verify-old';
  static const String phoneChangeVerifyNew =
      '/customer/phone-change/verify-new';
  static const String phoneChangeResend = '/customer/phone-change/resend';
  static const String phoneChangeConfirm = '/customer/phone-change/confirm';
  static const String phoneChangeCancel = '/customer/phone-change/cancel';
  static const String phoneChangeAuditLogs =
      '/customer/phone-change/audit-logs';

  // Catalogue, Search, Deals & New Launches
  static const String taxonomy = '/taxonomy';
  static const String navigation = '/navigation';
  static const String categories = '/categories';
  static String categoryBySlug(String slug) =>
      '/categories/${Uri.encodeComponent(slug)}';
  static const String brands = '/brands';
  static const String deals = '/deals';
  static String dealOrOfferById(String idOrCode) =>
      '/deals/${Uri.encodeComponent(idOrCode)}';
  static const String validateOffer = '/offers/validate';
  static const String filters = '/filters';
  static const String newLaunches = '/new-launches';
  static String newLaunchBySlug(String slug) =>
      '/new-launches/${Uri.encodeComponent(slug)}';
  static const String products = '/products';
  static String productBySlug(String slug) =>
      '/products/${Uri.encodeComponent(slug)}';
  static String productReviews(String idOrSlug) =>
      '/products/${Uri.encodeComponent(idOrSlug)}/reviews';
  static const String search = '/search';

  // Cart, Serviceability & Checkout
  static const String cart = '/cart';
  static const String cartItems = '/cart/items';
  static const String cartMerge = '/cart/merge';
  static const String cartCalculate = '/cart/calculate';
  static const String cartValidate = '/cart/validate';
  static const String coupons = '/coupons';
  static const String validateCoupon = '/coupons/validate';
  static const String serviceabilityCheck = '/serviceability/check';
  static String serviceabilityPincodeLookup(String pincode) =>
      '/serviceability/pincode/${Uri.encodeComponent(pincode)}';
  static const String bengaluruZones = '/serviceability/bengaluru-zones';
  static const String validateCheckout = '/checkout/validate';

  // Razorpay Payments
  static const String razorpayConfig = '/payments/razorpay/config';
  static const String razorpayOrder = '/payments/razorpay/order';
  static const String razorpayVerify = '/payments/razorpay/verify';
  static const String razorpayFail = '/payments/razorpay/fail';
  static String razorpayReconcile(String orderId) =>
      '/payments/razorpay/reconcile/${Uri.encodeComponent(orderId)}';
  static String orderPaymentHistory(String orderId) =>
      '/payments/order/${Uri.encodeComponent(orderId)}';
  static String razorpayRefund(String orderId) =>
      '/payments/razorpay/refund/${Uri.encodeComponent(orderId)}';

  // Wallet
  static const String wallet = '/wallet';
  static const String walletTransactions = '/wallet/transactions';
  static String walletTransactionById(String id) =>
      '/wallet/transactions/${Uri.encodeComponent(id)}';
  static const String walletEligibility = '/wallet/eligibility';
  static const String walletTopupCreateOrder = '/wallet/topup/create-order';
  static const String walletTopupVerify = '/wallet/topup/verify';
  static const String walletTopupFail = '/wallet/topup/fail';
  static String walletTopupReconcile(String txnId) =>
      '/wallet/topup/reconcile/${Uri.encodeComponent(txnId)}';

  // Orders, Tracking & Invoices
  static const String orders = '/orders';
  static String orderById(String idOrNumber) =>
      '/orders/${Uri.encodeComponent(idOrNumber)}';
  static String orderTrack(String idOrNumber) =>
      '/orders/${Uri.encodeComponent(idOrNumber)}/track';
  static String orderDetails(String idOrNumber) =>
      '/orders/${Uri.encodeComponent(idOrNumber)}/details';
  static String orderInvoices(String idOrNumber) =>
      '/orders/${Uri.encodeComponent(idOrNumber)}/invoices';
  static String orderInvoicePdf(String idOrNumber, String invoiceId) =>
      '/orders/${Uri.encodeComponent(idOrNumber)}/invoices/${Uri.encodeComponent(invoiceId)}/pdf';
  static String orderSummaryPdf(String idOrNumber) =>
      '/orders/${Uri.encodeComponent(idOrNumber)}/summary/pdf';
  static String orderCancel(String id) =>
      '/orders/${Uri.encodeComponent(id)}/cancel';
  static String orderCancelEligibility(String idOrNumber) =>
      '/orders/${Uri.encodeComponent(idOrNumber)}/cancel-eligibility';
  static String orderRefunds(String idOrNumber) =>
      '/orders/${Uri.encodeComponent(idOrNumber)}/refunds';
  static String orderReturns(String idOrNumber) =>
      '/orders/${Uri.encodeComponent(idOrNumber)}/returns';
  static String orderReturn(String id) =>
      '/orders/${Uri.encodeComponent(id)}/return';
  static String orderReportIssue(String idOrNumber) =>
      '/orders/${Uri.encodeComponent(idOrNumber)}/report-issue';

  // Membership & Subscriptions
  static const String membershipPlans = '/membership/plans';
  static const String membershipBenefits = '/membership/benefits';
  static const String membershipStatus = '/membership/status';
  static const String membershipHistory = '/membership/history';
  static String membershipTransactionById(String id) =>
      '/membership/history/${Uri.encodeComponent(id)}';
  static const String membershipCreateOrder =
      '/membership/purchase/create-order';
  static const String membershipVerify = '/membership/purchase/verify';
  static const String membershipFail = '/membership/purchase/fail';
  static String membershipReconcile(String txnId) =>
      '/membership/purchase/reconcile/${Uri.encodeComponent(txnId)}';

  // Notifications, Support & Content
  static const String notifications = '/notifications';
  static const String notificationsUnreadCount = '/notifications/unread-count';
  static String notificationRead(String id) =>
      '/notifications/${Uri.encodeComponent(id)}/read';
  static const String notificationsMarkAllRead = '/notifications/mark-all-read';
  static String notificationDelete(String id) =>
      '/notifications/${Uri.encodeComponent(id)}';
  static const String notificationsClearRead = '/notifications/clear-read';
  static const String notificationsClearAll = '/notifications/clear-all';
  static const String notificationsPreferences = '/notifications/preferences';
  static const String notificationsDeviceToken = '/notifications/device-token';
  static const String supportCategories = '/support/categories';
  static const String supportTickets = '/support/tickets';
  static String supportTicketById(String id) =>
      '/support/tickets/${Uri.encodeComponent(id)}';
  static String supportTicketMessages(String id) =>
      '/support/tickets/${Uri.encodeComponent(id)}/messages';
  static const String supportAttachments = '/support/attachments';
  static String supportAttachmentByKey(String storageKey) =>
      '/support/attachments/${Uri.encodeComponent(storageKey)}';
  static const String faqs = '/faqs';
  static const String knowledgeHub = '/knowledge-hub';
  static String knowledgeHubArticle(String slug) =>
      '/knowledge-hub/${Uri.encodeComponent(slug)}';
  static const String contact = '/contact';

  // Construction Calculator
  static const String constructionCalculatorConfig =
      '/construction-calculator/config';
  static const String constructionCalculatorCalculate =
      '/construction-calculator/calculate';
  static const String constructionCalculatorProjects =
      '/construction-calculator/projects';
  static String constructionCalculatorProjectById(String id) =>
      '/construction-calculator/projects/${Uri.encodeComponent(id)}';
  static const String constructionCalculatorQuotes =
      '/construction-calculator/quotes';
}
