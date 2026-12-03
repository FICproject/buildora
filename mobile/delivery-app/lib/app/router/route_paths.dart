/// Canonical route paths matching Phase 1 navigation specification.
class RoutePaths {
  RoutePaths._();

  static const String splash = '/splash';
  static const String onboarding = '/onboarding';
  static const String login = '/login';
  static const String register = '/register';
  static const String otpVerification = '/otp-verification';
  static const String accountStatus = '/account-status';
  static const String kyc = '/kyc';
  static const String kycStatus = '/kyc-status';

  // Primary 5-tab operational destinations
  static const String dashboard = '/dashboard';
  static const String deliveryRequests = '/delivery-requests';
  static const String deliveryRequestDetail = '/delivery-requests/:id';
  static const String earnings = '/earnings';
  static const String settlementHistory = '/earnings/settlements';
  static const String settlementDetail = '/earnings/settlements/:id';
  static String settlementDetailFor(String id) =>
      '/earnings/settlements/${Uri.encodeComponent(id)}';
  static const String history = '/history';
  static const String historyDetail = '/history/:id';
  static String historyDetailFor(String id) =>
      '/history/${Uri.encodeComponent(id)}';
  static const String profile = '/profile';
  static const String profilePersonalInfo = '/profile/personal-info';
  static const String profileEdit = '/profile/edit';
  static const String profileVehicle = '/profile/vehicle';
  static const String profileBankAccount = '/profile/bank-account';
  static const String profileSecurity = '/profile/security';

  // Operational & account secondary destinations
  static const String activeDelivery = '/active-delivery';
  static const String pickup = '/pickup';
  static const String deliveryCompletion = '/delivery-completion';
  static const String notifications = '/notifications';
  static const String notificationPreferences = '/notifications/preferences';
  static const String settings = '/settings';
  static const String support = '/support';
  static const String helpCentre = '/support/help';
  static const String createSupportTicket = '/support/new';
  static const String supportTicketDetail = '/support/tickets/:id';
  static String supportTicketDetailFor(String id) =>
      '/support/tickets/${Uri.encodeComponent(id)}';
}
