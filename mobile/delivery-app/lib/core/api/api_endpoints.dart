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

  // Verified existing Serviceability & Shared Notification Center endpoints
  static String pincodeServiceability(String pincode) =>
      '/serviceability/pincode/${Uri.encodeComponent(pincode)}';
  static const String notifications = '/notifications';
  static const String notificationsUnreadCount = '/notifications/unread-count';
  static String markNotificationRead(String id) =>
      '/notifications/${Uri.encodeComponent(id)}/read';
  static const String markAllNotificationsRead = '/notifications/mark-all-read';
  static const String notificationPreferences = '/notifications/preferences';
}
