import 'package:equatable/equatable.dart';

enum PartnerAvailabilityStatus {
  offline,
  online,
  busy;

  static PartnerAvailabilityStatus fromWire(String? raw) {
    switch ((raw ?? '').trim().toUpperCase()) {
      case 'ONLINE':
        return PartnerAvailabilityStatus.online;
      case 'BUSY':
        return PartnerAvailabilityStatus.busy;
      case 'OFFLINE':
      default:
        return PartnerAvailabilityStatus.offline;
    }
  }

  String get label => switch (this) {
        PartnerAvailabilityStatus.online => 'Online',
        PartnerAvailabilityStatus.busy => 'Busy (Active Delivery)',
        PartnerAvailabilityStatus.offline => 'Offline',
      };
}

class DashboardPartnerSummary extends Equatable {
  final String id;
  final String tenantId;
  final String fullName;
  final String phone;
  final String city;
  final String state;
  final String pincode;
  final String status;
  final String kycStatus;
  final String? profilePhotoPath;
  final String? vehicleType;
  final String? vehicleLabel;
  final String? vehicleNumber;
  final int? maxWeightKg;

  const DashboardPartnerSummary({
    required this.id,
    required this.tenantId,
    required this.fullName,
    required this.phone,
    this.city = '',
    this.state = '',
    this.pincode = '',
    required this.status,
    required this.kycStatus,
    this.profilePhotoPath,
    this.vehicleType,
    this.vehicleLabel,
    this.vehicleNumber,
    this.maxWeightKg,
  });

  bool get isOperationalApproved =>
      (status == 'APPROVED' || status == 'ACTIVE') &&
      (kycStatus == 'APPROVED' || kycStatus == 'VERIFIED');

  @override
  List<Object?> get props => [
        id,
        tenantId,
        fullName,
        phone,
        city,
        state,
        pincode,
        status,
        kycStatus,
        profilePhotoPath,
        vehicleType,
        vehicleLabel,
        vehicleNumber,
        maxWeightKg,
      ];
}

class DashboardAvailabilityState extends Equatable {
  final PartnerAvailabilityStatus status;
  final bool isOnline;
  final bool canGoOnline;
  final bool canGoOffline;
  final String? blockedReason;
  final String? updatedAt;

  const DashboardAvailabilityState({
    this.status = PartnerAvailabilityStatus.offline,
    this.isOnline = false,
    this.canGoOnline = false,
    this.canGoOffline = false,
    this.blockedReason,
    this.updatedAt,
  });

  DashboardAvailabilityState copyWith({
    PartnerAvailabilityStatus? status,
    bool? isOnline,
    bool? canGoOnline,
    bool? canGoOffline,
    String? blockedReason,
    bool clearBlockedReason = false,
    String? updatedAt,
  }) {
    return DashboardAvailabilityState(
      status: status ?? this.status,
      isOnline: isOnline ?? this.isOnline,
      canGoOnline: canGoOnline ?? this.canGoOnline,
      canGoOffline: canGoOffline ?? this.canGoOffline,
      blockedReason:
          clearBlockedReason ? null : (blockedReason ?? this.blockedReason),
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  @override
  List<Object?> get props => [
        status,
        isOnline,
        canGoOnline,
        canGoOffline,
        blockedReason,
        updatedAt,
      ];
}

class DashboardTodaySummary extends Equatable {
  final String date;
  final int assignedCount;
  final int activeCount;
  final int completedCount;
  final int pendingCount;
  final int failedOrCancelledCount;

  const DashboardTodaySummary({
    this.date = '',
    this.assignedCount = 0,
    this.activeCount = 0,
    this.completedCount = 0,
    this.pendingCount = 0,
    this.failedOrCancelledCount = 0,
  });

  @override
  List<Object?> get props => [
        date,
        assignedCount,
        activeCount,
        completedCount,
        pendingCount,
        failedOrCancelledCount,
      ];
}

class DashboardDeliverySummary extends Equatable {
  final int newAvailableCount;
  final int activeCount;
  final int completedCount;
  final int failedOrCancelledCount;
  final int totalAssignedCount;

  const DashboardDeliverySummary({
    this.newAvailableCount = 0,
    this.activeCount = 0,
    this.completedCount = 0,
    this.failedOrCancelledCount = 0,
    this.totalAssignedCount = 0,
  });

  @override
  List<Object?> get props => [
        newAvailableCount,
        activeCount,
        completedCount,
        failedOrCancelledCount,
        totalAssignedCount,
      ];
}

class DashboardActiveDeliverySummary extends Equatable {
  final String vendorOrderId;
  final String orderNumber;
  final String status;
  final String pickupWarehouseName;
  final String pickupArea;
  final String dropArea;
  final int? packageCount;
  final double? totalWeightKg;
  final String? updatedAt;

  const DashboardActiveDeliverySummary({
    required this.vendorOrderId,
    required this.orderNumber,
    required this.status,
    required this.pickupWarehouseName,
    required this.pickupArea,
    required this.dropArea,
    this.packageCount,
    this.totalWeightKg,
    this.updatedAt,
  });

  @override
  List<Object?> get props => [
        vendorOrderId,
        orderNumber,
        status,
        pickupWarehouseName,
        pickupArea,
        dropArea,
        packageCount,
        totalWeightKg,
        updatedAt,
      ];
}

class DashboardEarningsSummary extends Equatable {
  final bool configured;
  final String currency;
  final double? todayEarnings;
  final double? weeklyEarnings;
  final double? availableBalance;
  final String? settlementStatus;
  final String? unavailableReason;

  const DashboardEarningsSummary({
    this.configured = false,
    this.currency = 'INR',
    this.todayEarnings,
    this.weeklyEarnings,
    this.availableBalance,
    this.settlementStatus,
    this.unavailableReason,
  });

  @override
  List<Object?> get props => [
        configured,
        currency,
        todayEarnings,
        weeklyEarnings,
        availableBalance,
        settlementStatus,
        unavailableReason,
      ];
}

class DashboardPerformanceSummary extends Equatable {
  final int completedDeliveries;
  final double? deliverySuccessRate;
  final double? acceptanceRate;
  final double? customerRating;

  const DashboardPerformanceSummary({
    this.completedDeliveries = 0,
    this.deliverySuccessRate,
    this.acceptanceRate,
    this.customerRating,
  });

  @override
  List<Object?> get props => [
        completedDeliveries,
        deliverySuccessRate,
        acceptanceRate,
        customerRating,
      ];
}

class DashboardActivityItem extends Equatable {
  final String shipmentId;
  final String vendorOrderId;
  final String orderNumber;
  final String status;
  final String pickupWarehouseName;
  final String dropArea;
  final int? packageCount;
  final double? totalWeightKg;
  final String? updatedAt;

  const DashboardActivityItem({
    required this.shipmentId,
    required this.vendorOrderId,
    required this.orderNumber,
    required this.status,
    required this.pickupWarehouseName,
    required this.dropArea,
    this.packageCount,
    this.totalWeightKg,
    this.updatedAt,
  });

  @override
  List<Object?> get props => [
        shipmentId,
        vendorOrderId,
        orderNumber,
        status,
        pickupWarehouseName,
        dropArea,
        packageCount,
        totalWeightKg,
        updatedAt,
      ];
}

class DashboardAlertItem extends Equatable {
  final String id;
  final String type;
  final String title;
  final String message;
  final String severity;
  final bool read;
  final String createdAt;

  const DashboardAlertItem({
    required this.id,
    required this.type,
    required this.title,
    required this.message,
    required this.severity,
    required this.read,
    required this.createdAt,
  });

  @override
  List<Object?> get props => [
        id,
        type,
        title,
        message,
        severity,
        read,
        createdAt,
      ];
}

class DeviceReadinessSnapshot extends Equatable {
  final bool networkConnected;
  final bool locationServiceEnabled;
  final bool locationPermissionGranted;
  final bool locationPermissionPermanentlyDenied;
  final bool notificationPermissionGranted;

  const DeviceReadinessSnapshot({
    this.networkConnected = true,
    this.locationServiceEnabled = false,
    this.locationPermissionGranted = false,
    this.locationPermissionPermanentlyDenied = false,
    this.notificationPermissionGranted = false,
  });

  bool get isReadyToGoOnline =>
      networkConnected && locationServiceEnabled && locationPermissionGranted;

  @override
  List<Object?> get props => [
        networkConnected,
        locationServiceEnabled,
        locationPermissionGranted,
        locationPermissionPermanentlyDenied,
        notificationPermissionGranted,
      ];
}

class PartnerDashboardSnapshot extends Equatable {
  final DashboardPartnerSummary partner;
  final DashboardAvailabilityState availability;
  final DashboardTodaySummary todaySummary;
  final DashboardDeliverySummary deliverySummary;
  final DashboardActiveDeliverySummary? activeDeliverySummary;
  final DashboardEarningsSummary earnings;
  final DashboardPerformanceSummary performance;
  final List<DashboardActivityItem> recentActivity;
  final List<DashboardAlertItem> alerts;
  final int unreadNotificationsCount;
  final String syncedAt;

  const PartnerDashboardSnapshot({
    required this.partner,
    required this.availability,
    required this.todaySummary,
    required this.deliverySummary,
    this.activeDeliverySummary,
    required this.earnings,
    required this.performance,
    this.recentActivity = const [],
    this.alerts = const [],
    this.unreadNotificationsCount = 0,
    required this.syncedAt,
  });

  PartnerDashboardSnapshot copyWith({
    DashboardAvailabilityState? availability,
    int? unreadNotificationsCount,
  }) {
    return PartnerDashboardSnapshot(
      partner: partner,
      availability: availability ?? this.availability,
      todaySummary: todaySummary,
      deliverySummary: deliverySummary,
      activeDeliverySummary: activeDeliverySummary,
      earnings: earnings,
      performance: performance,
      recentActivity: recentActivity,
      alerts: alerts,
      unreadNotificationsCount:
          unreadNotificationsCount ?? this.unreadNotificationsCount,
      syncedAt: syncedAt,
    );
  }

  @override
  List<Object?> get props => [
        partner,
        availability,
        todaySummary,
        deliverySummary,
        activeDeliverySummary,
        earnings,
        performance,
        recentActivity,
        alerts,
        unreadNotificationsCount,
        syncedAt,
      ];
}
