import 'package:dio/dio.dart';

import '../../../core/constants/api_endpoints.dart';
import '../../../core/constants/app_constants.dart';
import '../../../core/errors/app_exception.dart';
import '../../../core/errors/error_mapper.dart';
import '../../../core/network/api_client.dart';
import '../../../core/routing/route_names.dart';
import 'models/notification_models.dart';

/// Direct REST transport for `/api/v1/notifications*` and pre-navigation
/// ownership validation for deep-linked domain resources.
class NotificationsApiService {
  NotificationsApiService(this._apiClient);

  final ApiClient _apiClient;

  static final Options _vendorPortalOptions = Options(
    headers: <String, String>{'X-Portal': AppConstants.portalHeaderValue},
  );

  Future<NotificationFeedPage> fetchNotifications({
    NotificationCategoryFilter category = NotificationCategoryFilter.all,
    NotificationReadFilter readFilter = NotificationReadFilter.all,
    String? search,
    int page = 1,
    int limit = 20,
    CancelToken? cancelToken,
  }) async {
    try {
      final response = await _apiClient.rawDio.get<dynamic>(
        ApiEndpoints.notifications,
        options: _vendorPortalOptions,
        cancelToken: cancelToken,
        queryParameters: <String, dynamic>{
          if (category != NotificationCategoryFilter.all)
            'type': category.apiValue,
          if (readFilter != NotificationReadFilter.all)
            'readStatus': readFilter.apiValue,
          if (search != null && search.trim().isNotEmpty)
            'search': search.trim(),
          'page': page,
          'limit': limit,
        },
      );
      final raw = response.data;
      if (raw is Map) {
        return NotificationFeedPage.fromJson(Map<String, dynamic>.from(raw));
      }
      return const NotificationFeedPage();
    } catch (error) {
      throw ErrorMapper.map(error);
    }
  }

  Future<int> fetchUnreadCount() async {
    try {
      final response = await _apiClient.rawDio.get<dynamic>(
        ApiEndpoints.notificationsUnreadCount,
        options: _vendorPortalOptions,
      );
      final raw = response.data;
      if (raw is Map) {
        final data = raw['data'] is Map
            ? Map<String, dynamic>.from(raw['data'] as Map)
            : raw;
        return (data['unreadCount'] as num?)?.toInt() ?? 0;
      }
      return 0;
    } catch (error) {
      throw ErrorMapper.map(error);
    }
  }

  Future<VendorNotificationItem> fetchNotificationById(String id) async {
    try {
      final response = await _apiClient.rawDio.get<dynamic>(
        ApiEndpoints.notificationDetail(id),
        options: _vendorPortalOptions,
      );
      final raw = response.data;
      final map = raw is Map && raw['data'] is Map
          ? Map<String, dynamic>.from(raw['data'] as Map)
          : Map<String, dynamic>.from(raw as Map);
      return VendorNotificationItem.fromJson(map);
    } catch (error) {
      throw ErrorMapper.map(error);
    }
  }

  Future<VendorNotificationItem> markAsRead(String id) async {
    try {
      final response = await _apiClient.rawDio.patch<dynamic>(
        ApiEndpoints.notificationMarkRead(id),
        options: _vendorPortalOptions,
      );
      final raw = response.data;
      final map = raw is Map && raw['data'] is Map
          ? Map<String, dynamic>.from(raw['data'] as Map)
          : <String, dynamic>{'id': id, 'isRead': true, 'read': true};
      return VendorNotificationItem.fromJson(map);
    } catch (error) {
      throw ErrorMapper.map(error);
    }
  }

  Future<int> markAllAsRead() async {
    try {
      final response = await _apiClient.rawDio.post<dynamic>(
        ApiEndpoints.notificationsMarkAllRead,
        options: _vendorPortalOptions,
      );
      final raw = response.data;
      if (raw is Map && raw['data'] is Map) {
        return ((raw['data'] as Map)['markedCount'] as num?)?.toInt() ?? 0;
      }
      return 0;
    } catch (error) {
      throw ErrorMapper.map(error);
    }
  }

  Future<void> clearOne(String id) async {
    try {
      await _apiClient.rawDio.delete<dynamic>(
        ApiEndpoints.notificationDetail(id),
        options: _vendorPortalOptions,
      );
    } catch (error) {
      throw ErrorMapper.map(error);
    }
  }

  Future<int> clearRead() async {
    try {
      final response = await _apiClient.rawDio.delete<dynamic>(
        ApiEndpoints.notificationsClearRead,
        options: _vendorPortalOptions,
      );
      final raw = response.data;
      if (raw is Map && raw['data'] is Map) {
        return ((raw['data'] as Map)['clearedCount'] as num?)?.toInt() ?? 0;
      }
      return 0;
    } catch (error) {
      throw ErrorMapper.map(error);
    }
  }

  Future<int> clearAll() async {
    try {
      final response = await _apiClient.rawDio.delete<dynamic>(
        ApiEndpoints.notificationsClearAll,
        options: _vendorPortalOptions,
      );
      final raw = response.data;
      if (raw is Map && raw['data'] is Map) {
        return ((raw['data'] as Map)['clearedCount'] as num?)?.toInt() ?? 0;
      }
      return 0;
    } catch (error) {
      throw ErrorMapper.map(error);
    }
  }

  Future<NotificationPreferencesModel> fetchPreferences() async {
    try {
      final response = await _apiClient.rawDio.get<dynamic>(
        ApiEndpoints.notificationsPreferences,
        options: _vendorPortalOptions,
      );
      final raw = response.data;
      if (raw is Map) {
        return NotificationPreferencesModel.fromJson(
          Map<String, dynamic>.from(raw),
        );
      }
      return const NotificationPreferencesModel();
    } catch (error) {
      throw ErrorMapper.map(error);
    }
  }

  Future<NotificationPreferencesModel> updatePreferences(
    NotificationPreferencesModel next,
  ) async {
    try {
      final response = await _apiClient.rawDio.put<dynamic>(
        ApiEndpoints.notificationsPreferences,
        data: next.toUpdatePayload(),
        options: _vendorPortalOptions,
      );
      final raw = response.data;
      if (raw is Map) {
        return NotificationPreferencesModel.fromJson(
          Map<String, dynamic>.from(raw),
        );
      }
      return next;
    } catch (error) {
      throw ErrorMapper.map(error);
    }
  }

  Future<bool> registerDeviceToken({
    required String token,
    required String platform,
    String? deviceId,
    String? appVersion,
  }) async {
    try {
      final response = await _apiClient.rawDio.post<dynamic>(
        ApiEndpoints.notificationsDeviceToken,
        options: _vendorPortalOptions,
        data: <String, dynamic>{
          'token': token,
          'platform': platform,
          if (deviceId != null) 'deviceId': deviceId,
          if (appVersion != null) 'appVersion': appVersion,
        },
      );
      final raw = response.data;
      if (raw is Map && raw['data'] is Map) {
        return (raw['data'] as Map)['fcmServerConfigured'] == true;
      }
      return false;
    } catch (error) {
      throw ErrorMapper.map(error);
    }
  }

  Future<void> deregisterDeviceToken({String? token}) async {
    try {
      await _apiClient.rawDio.delete<dynamic>(
        ApiEndpoints.notificationsDeviceToken,
        options: _vendorPortalOptions,
        queryParameters: <String, dynamic>{
          if (token != null && token.isNotEmpty) 'token': token,
        },
      );
    } catch (error) {
      throw ErrorMapper.map(error);
    }
  }

  /// Validates resource existence and vendor ownership via the backend before
  /// deep-linking so stale or unauthorized references fail gracefully.
  Future<NotificationDeepLinkTarget> verifyAndResolveDeepLinkTarget(
    VendorNotificationItem item,
  ) async {
    final url = (item.actionUrl ?? '').trim();

    Future<bool> verifyGet(String path) async {
      await _apiClient.rawDio.get<dynamic>(path);
      return true;
    }

    try {
      final ordRef = item.orderId ?? item.orderNumber;
      if (ordRef != null &&
          (item.category == NotificationCategoryFilter.order ||
              url.startsWith('/orders'))) {
        await verifyGet(ApiEndpoints.vendorOrderDetail(ordRef));
        return NotificationDeepLinkTarget(
          routePath: '${RoutePaths.orders}/$ordRef',
        );
      }

      if (item.productId != null &&
          item.category == NotificationCategoryFilter.stock) {
        await verifyGet(ApiEndpoints.vendorProductDetail(item.productId!));
        return NotificationDeepLinkTarget(
          routePath: '${RoutePaths.inventory}/${item.productId}',
        );
      }

      if (item.productId != null &&
          (item.category == NotificationCategoryFilter.product ||
              url.startsWith('/products'))) {
        await verifyGet(ApiEndpoints.vendorProductDetail(item.productId!));
        return NotificationDeepLinkTarget(
          routePath: '${RoutePaths.products}/${item.productId}',
        );
      }

      if (item.warehouseId != null &&
          (item.category == NotificationCategoryFilter.warehouse ||
              url.startsWith('/warehouses'))) {
        await verifyGet(ApiEndpoints.vendorWarehouseDetail(item.warehouseId!));
        return NotificationDeepLinkTarget(
          routePath: '${RoutePaths.warehouses}/${item.warehouseId}',
        );
      }

      if (item.settlementId != null &&
          (item.category == NotificationCategoryFilter.settlement ||
              url.startsWith('/settlements') ||
              url.startsWith('/earnings'))) {
        await verifyGet(
            ApiEndpoints.vendorSettlementDetail(item.settlementId!));
        return NotificationDeepLinkTarget(
          routePath: '${RoutePaths.earnings}/settlements/${item.settlementId}',
        );
      }

      if (url.startsWith('/orders')) {
        return const NotificationDeepLinkTarget(routePath: RoutePaths.orders);
      }
      if (url.startsWith('/products')) {
        return const NotificationDeepLinkTarget(routePath: RoutePaths.products);
      }
      if (url.startsWith('/inventory')) {
        return const NotificationDeepLinkTarget(
            routePath: RoutePaths.inventory);
      }
      if (url.startsWith('/warehouses')) {
        return const NotificationDeepLinkTarget(
            routePath: RoutePaths.warehouses);
      }
      if (url.startsWith('/settlements') || url.startsWith('/earnings')) {
        return const NotificationDeepLinkTarget(routePath: RoutePaths.earnings);
      }
      if (url.startsWith('/reports')) {
        return const NotificationDeepLinkTarget(routePath: RoutePaths.reports);
      }
      if (item.ticketId != null &&
          (item.category == NotificationCategoryFilter.support ||
              url.startsWith('/support'))) {
        await verifyGet(ApiEndpoints.vendorSupportTicketDetail(item.ticketId!));
        return NotificationDeepLinkTarget(
          routePath: '${RoutePaths.support}/${item.ticketId}',
        );
      }
      if (url.startsWith('/support/')) {
        final rawId = url.substring('/support/'.length).split('?').first.trim();
        if (rawId.isNotEmpty) {
          await verifyGet(ApiEndpoints.vendorSupportTicketDetail(rawId));
          return NotificationDeepLinkTarget(
            routePath: '${RoutePaths.support}/$rawId',
          );
        }
      }
      if (url.startsWith('/support')) {
        return const NotificationDeepLinkTarget(routePath: RoutePaths.support);
      }
      if (url.startsWith('/returns')) {
        return const NotificationDeepLinkTarget(routePath: RoutePaths.returns);
      }
      if (url.startsWith('/invoices')) {
        return const NotificationDeepLinkTarget(routePath: RoutePaths.invoices);
      }
      if (url.startsWith('/pricing-offers')) {
        return const NotificationDeepLinkTarget(
            routePath: RoutePaths.pricingOffers);
      }
      if (url.startsWith('/new-launches')) {
        return const NotificationDeepLinkTarget(
            routePath: RoutePaths.newLaunches);
      }
      if (url.startsWith('/customers')) {
        return const NotificationDeepLinkTarget(
            routePath: RoutePaths.customers);
      }
      if (url.startsWith('/overview') || url.startsWith('/dashboard')) {
        return const NotificationDeepLinkTarget(
            routePath: RoutePaths.dashboard);
      }
      if (url.startsWith('/profile')) {
        return const NotificationDeepLinkTarget(
          routePath: RoutePaths.businessProfile,
        );
      }

      return NotificationDeepLinkTarget(
        routePath: '${RoutePaths.notifications}/${item.id}',
      );
    } on DioException catch (err) {
      final mapped = ErrorMapper.map(err);
      return NotificationDeepLinkTarget(
        routePath: '${RoutePaths.notifications}/${item.id}',
        isAvailable: false,
        unavailableReason: mapped.kind == AppErrorKind.notFound
            ? 'The referenced record no longer exists or has expired.'
            : mapped.kind == AppErrorKind.forbidden
                ? 'Access denied for this referenced resource.'
                : mapped.message,
      );
    } catch (error) {
      return NotificationDeepLinkTarget(
        routePath: '${RoutePaths.notifications}/${item.id}',
        isAvailable: false,
        unavailableReason: error.toString(),
      );
    }
  }
}
