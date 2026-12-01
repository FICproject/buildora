/// Centralized GoRouter path constants for all BUILDORA 60 Customer Mobile modules.
class RouteNames {
  RouteNames._();

  // Auth & Launch
  static const String splash = '/splash';
  static const String onboarding = '/onboarding';
  static const String login = '/login';
  static const String otp = '/otp';
  static const String register = '/register';

  // Persistent Shell Tabs
  static const String home = '/';
  static const String categories = '/categories';
  static const String cart = '/cart';
  static const String orders = '/orders';
  static const String account = '/account';

  // Storefront & Discovery
  static const String search = '/search';
  static const String productListing = '/products';
  static const String categoryProducts = '/categories/:slug';
  static const String productDetails = '/products/:slug';
  static const String deals = '/deals';
  static const String newLaunches = '/new-launches';
  static const String wishlist = '/wishlist';

  // Checkout, Payments & Wallet
  static const String addresses = '/addresses';
  static const String checkout = '/checkout';
  static const String payment = '/payment';
  static const String wallet = '/wallet';

  // Post-Order & Tracking
  static const String orderDetails = '/orders/:orderId';
  static const String orderTracking = '/orders/:orderId/track';

  // Account, Support & Settings
  static const String membership = '/membership';
  static const String notifications = '/notifications';
  static const String profile = '/profile';
  static const String support = '/support';
  static const String settings = '/settings';
}
