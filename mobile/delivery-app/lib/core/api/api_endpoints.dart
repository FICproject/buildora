/// Centralized `/api/v1` endpoint registry grounded in `services/backend/api`.
class ApiEndpoints {
  ApiEndpoints._();

  // Verified existing backend health & configuration
  static const String health = '/health';

  // Phase 3 Active Delivery Partner Authentication endpoints (`DeliveryPartnersModule`)
  static const String authRequestOtp = '/delivery-partner/auth/request-otp';
  static const String authVerifyOtp = '/delivery-partner/auth/verify-otp';
  static const String authRegister = '/delivery-partner/auth/register';
  static const String authRefresh = '/delivery-partner/auth/refresh';
  static const String authSession = '/delivery-partner/auth/session';
  static const String authLogout = '/delivery-partner/auth/logout';

  // Phase 4 Active Delivery Partner Onboarding & KYC endpoints
  static const String kycRequirements = '/delivery-partner/kyc/requirements';
  static const String kycStatus = '/delivery-partner/kyc/status';
  static const String onboarding = '/delivery-partner/onboarding';
  static const String kycUpload = '/delivery-partner/kyc/upload';
  static String kycDeleteDocument(String docId) =>
      '/delivery-partner/kyc/documents/${Uri.encodeComponent(docId)}';
  static String kycDocumentFile(String docId) =>
      '/delivery-partner/kyc/documents/${Uri.encodeComponent(docId)}/file';

  // Phase 5 Active Delivery Partner Dashboard & Availability endpoints
  static const String dashboard = '/delivery-partner/dashboard';
  static const String availability = '/delivery-partner/availability';

  // Phase 9 Live GPS Location & Tracking endpoints
  static const String locationActive = '/delivery-partner/location/active';
  static const String locationUpdate = '/delivery-partner/location';
  static const String locationStop = '/delivery-partner/location/stop';

  // Phase 6 Delivery Requests & Assignment endpoints (`DeliveryController`)
  static const String deliveryRequests = '/delivery/requests';
  static String deliveryRequestDetail(String id) =>
      '/delivery/requests/${Uri.encodeComponent(id)}';
  static const String activeAssignments = '/delivery/assignments/active';
  static const String availableOrders = '/delivery/available-orders';
  static String acceptAssignment(String orderId) =>
      '/delivery/assignments/${Uri.encodeComponent(orderId)}/accept';
  static String rejectAssignment(String orderId) =>
      '/delivery/assignments/${Uri.encodeComponent(orderId)}/reject';
  static String arrivePickupAssignment(String orderId) =>
      '/delivery/assignments/${Uri.encodeComponent(orderId)}/arrive-pickup';
  static String pickupEvidenceUpload(String orderId) =>
      '/delivery/assignments/${Uri.encodeComponent(orderId)}/pickup-evidence';
  static String pickupIssueAssignment(String orderId) =>
      '/delivery/assignments/${Uri.encodeComponent(orderId)}/pickup-issue';
  static String pickupAssignment(String orderId) =>
      '/delivery/assignments/${Uri.encodeComponent(orderId)}/pickup';
  static String outForDeliveryAssignment(String orderId) =>
      '/delivery/assignments/${Uri.encodeComponent(orderId)}/out-for-delivery';
  static String verifyDeliveryOtpAssignment(String orderId) =>
      '/delivery/assignments/${Uri.encodeComponent(orderId)}/verify-delivery-otp';
  static String podEvidenceUpload(String orderId) =>
      '/delivery/assignments/${Uri.encodeComponent(orderId)}/pod-evidence';
  static String failedDeliveryAssignment(String orderId) =>
      '/delivery/assignments/${Uri.encodeComponent(orderId)}/failed-delivery';
  static String deliverAssignment(String orderId) =>
      '/delivery/assignments/${Uri.encodeComponent(orderId)}/deliver';

  // Phase 10 Delivery History endpoints (`DeliveryController`)
  static const String deliveryHistory = '/delivery/assignments/history';
  static String deliveryHistoryDetail(String id) =>
      '/delivery/assignments/history/${Uri.encodeComponent(id)}';

  // Phase 11 Earnings & Settlements endpoints (`DeliveryPartnerEarningsController`)
  static const String earningsSummary = '/delivery-partner/earnings/summary';
  static const String earningsDeliveries =
      '/delivery-partner/earnings/deliveries';
  static String earningsDeliveryDetail(String id) =>
      '/delivery-partner/earnings/deliveries/${Uri.encodeComponent(id)}';
  static const String earningsWallet = '/delivery-partner/earnings/wallet';
  static const String earningsSettlements =
      '/delivery-partner/earnings/settlements';
  static String earningsSettlementDetail(String id) =>
      '/delivery-partner/earnings/settlements/${Uri.encodeComponent(id)}';
  static const String earningsTransactions =
      '/delivery-partner/earnings/transactions';
  static const String earningsIncentives =
      '/delivery-partner/earnings/incentives';
  static const String earningsBankAccount =
      '/delivery-partner/earnings/bank-account';

  // Verified existing Serviceability & Shared Notification Center endpoints
  static String pincodeServiceability(String pincode) =>
      '/serviceability/pincode/${Uri.encodeComponent(pincode)}';
  static const String notifications = '/notifications';
  static const String notificationsUnreadCount = '/notifications/unread-count';
  static String markNotificationRead(String id) =>
      '/notifications/${Uri.encodeComponent(id)}/read';
  static const String markAllNotificationsRead = '/notifications/mark-all-read';
  static const String clearReadNotifications = '/notifications/clear-read';
  static String deleteNotification(String id) =>
      '/notifications/${Uri.encodeComponent(id)}';
  static const String notificationPreferences = '/notifications/preferences';
  static const String notificationDeviceToken = '/notifications/device-token';

  // Phase 12 Help Centre, FAQs & Delivery Partner Support endpoints
  static const String faqs = '/faqs';
  static const String knowledgeHub = '/knowledge-hub';
  static const String supportCategories =
      '/delivery-partner/support/categories';
  static const String supportTickets = '/delivery-partner/support/tickets';
  static String supportTicketDetail(String id) =>
      '/delivery-partner/support/tickets/${Uri.encodeComponent(id)}';
  static String supportTicketMessages(String id) =>
      '/delivery-partner/support/tickets/${Uri.encodeComponent(id)}/messages';
  static const String supportAttachments =
      '/delivery-partner/support/attachments';
  static String supportAttachmentFile(String storageKey) =>
      '/delivery-partner/support/attachments/${Uri.encodeComponent(storageKey)}';

  // Phase 13 Profile & Settings endpoints (`DeliveryPartnerProfileController`)
  static const String profile = '/delivery-partner/profile';
  static const String profilePhoto = '/delivery-partner/profile/photo';
  static const String profilePhotoFile = '/delivery-partner/profile/photo/file';
}
