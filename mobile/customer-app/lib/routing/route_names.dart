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
  static const String accountOverview = '/account/overview';

  // Storefront & Discovery
  static const String search = '/search';
  static const String productListing = '/products';
  static const String categoryProducts = '/categories/:slug';
  static const String categoryChildProducts = '/categories/:slug/:childSlug';
  static String categoryByChild(String slug, String childSlug) =>
      '/categories/${Uri.encodeComponent(slug)}/${Uri.encodeComponent(childSlug)}';
  static const String orderMaterials = '/order-materials';
  static const String orderMaterialsMain = '/order-materials/:mainSlug';
  static const String orderMaterialsChild =
      '/order-materials/:mainSlug/:childSlug';
  static const String brands = '/brands';
  static const String brandDetail = '/brands/:slug';
  static const String productDetails = '/products/:slug';
  static const String compare = '/compare';
  static const String deals = '/deals';
  static const String offers = '/offers';
  static String dealDetail(String idOrCode) =>
      '/deals/${Uri.encodeComponent(idOrCode)}';
  static const String newLaunches = '/new-launches';
  static String newLaunchBySlug(String slug) =>
      '/new-launches/${Uri.encodeComponent(slug)}';
  static String newLaunchBySlugAndChild(String slug, String childSlug) =>
      '/new-launches/${Uri.encodeComponent(slug)}/${Uri.encodeComponent(childSlug)}';
  static const String wishlist = '/wishlist';

  // Checkout, Payments & Wallet
  static const String addresses = '/addresses';
  static const String serviceability = '/serviceability';
  static const String checkout = '/checkout';
  static const String payment = '/payment';
  static const String wallet = '/wallet';

  // Post-Order & Tracking
  static const String orderDetails = '/orders/:orderId';
  static const String orderTracking = '/orders/:orderId/track';

  // Account, Support & Settings
  static const String membership = '/membership';
  static const String membershipPlans = '/membership/plans';
  static const String membershipBenefits = '/membership/benefits';
  static const String membershipHistory = '/membership/history';
  static String membershipTransactionDetail(String id) =>
      '/membership/history/${Uri.encodeComponent(id)}';
  static const String notifications = '/notifications';
  static const String notificationPreferences = '/notifications/preferences';
  static const String profile = '/profile';
  static const String editProfile = '/profile/edit';
  static const String changePhone = '/profile/change-phone';
  static const String support = '/support';
  static const String supportTickets = '/support/tickets';
  static const String supportNewTicket = '/support/new';
  static const String supportTicketDetails = '/support/tickets/:ticketId';
  static String supportTicketDetail(String id) =>
      '/support/tickets/${Uri.encodeComponent(id)}';
  static const String helpCentre = '/support/help';
  static const String faqs = '/support/faqs';
  static const String knowledgeHub = '/support/guides';
  static const String knowledgeArticle = '/support/guides/:slug';
  static String knowledgeArticleBySlug(String slug) =>
      '/support/guides/${Uri.encodeComponent(slug)}';
  static const String settings = '/settings';
  static const String about = '/about';
  static const String projects = '/projects';
  static const String accountProjects = '/account/projects';
  static const String materialEstimator = '/tools/material-estimator';
  static const String homeConstructionCalculator =
      '/tools/home-construction-calculator';
  static const String legalPolicy = '/legal/:type';
  static String legalPolicyPage(String type) =>
      '/legal/${Uri.encodeComponent(type.toLowerCase())}';
}
