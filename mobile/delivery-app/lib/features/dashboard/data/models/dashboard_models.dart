import '../../domain/entities/dashboard_entities.dart';

class DashboardPayloadParser {
  DashboardPayloadParser._();

  static PartnerDashboardSnapshot parseDashboard(Map<String, dynamic> json) {
    final data = json['data'] is Map<String, dynamic>
        ? json['data'] as Map<String, dynamic>
        : json;

    final partnerMap = data['partner'] as Map<String, dynamic>? ?? const {};
    final availMap = data['availability'] as Map<String, dynamic>? ?? const {};
    final todayMap = data['todaySummary'] as Map<String, dynamic>? ?? const {};
    final delMap = data['deliverySummary'] as Map<String, dynamic>? ?? const {};
    final activeMap = data['activeDeliverySummary'];
    final earningsMap = data['earnings'] as Map<String, dynamic>? ?? const {};
    final perfMap = data['performance'] as Map<String, dynamic>? ?? const {};
    final activityRaw = data['recentActivity'] as List<dynamic>? ?? const [];
    final alertsRaw = data['alerts'] as List<dynamic>? ?? const [];

    return PartnerDashboardSnapshot(
      partner: DashboardPartnerSummary(
        id: (partnerMap['id'] ?? '').toString(),
        tenantId: (partnerMap['tenantId'] ?? '').toString(),
        fullName: (partnerMap['fullName'] ?? '').toString(),
        phone: (partnerMap['phone'] ?? '').toString(),
        city: (partnerMap['city'] ?? '').toString(),
        state: (partnerMap['state'] ?? '').toString(),
        pincode: (partnerMap['pincode'] ?? '').toString(),
        status: (partnerMap['status'] ?? '').toString(),
        kycStatus: (partnerMap['kycStatus'] ?? '').toString(),
        profilePhotoPath: partnerMap['profilePhotoPath']?.toString(),
        vehicleType: partnerMap['vehicleType']?.toString(),
        vehicleLabel: partnerMap['vehicleLabel']?.toString(),
        vehicleNumber: partnerMap['vehicleNumber']?.toString(),
        maxWeightKg: (partnerMap['maxWeightKg'] as num?)?.toInt(),
      ),
      availability: parseAvailability(availMap),
      todaySummary: DashboardTodaySummary(
        date: (todayMap['date'] ?? '').toString(),
        assignedCount: (todayMap['assignedCount'] as num?)?.toInt() ?? 0,
        activeCount: (todayMap['activeCount'] as num?)?.toInt() ?? 0,
        completedCount: (todayMap['completedCount'] as num?)?.toInt() ?? 0,
        pendingCount: (todayMap['pendingCount'] as num?)?.toInt() ?? 0,
        failedOrCancelledCount:
            (todayMap['failedOrCancelledCount'] as num?)?.toInt() ?? 0,
      ),
      deliverySummary: DashboardDeliverySummary(
        newAvailableCount: (delMap['newAvailableCount'] as num?)?.toInt() ?? 0,
        activeCount: (delMap['activeCount'] as num?)?.toInt() ?? 0,
        completedCount: (delMap['completedCount'] as num?)?.toInt() ?? 0,
        failedOrCancelledCount:
            (delMap['failedOrCancelledCount'] as num?)?.toInt() ?? 0,
        totalAssignedCount:
            (delMap['totalAssignedCount'] as num?)?.toInt() ?? 0,
      ),
      activeDeliverySummary: activeMap is Map<String, dynamic>
          ? DashboardActiveDeliverySummary(
              vendorOrderId: (activeMap['vendorOrderId'] ?? '').toString(),
              orderNumber: (activeMap['orderNumber'] ?? '').toString(),
              status: (activeMap['status'] ?? '').toString(),
              pickupWarehouseName:
                  (activeMap['pickupWarehouseName'] ?? '').toString(),
              pickupArea: (activeMap['pickupArea'] ?? '').toString(),
              dropArea: (activeMap['dropArea'] ?? '').toString(),
              packageCount: (activeMap['packageCount'] as num?)?.toInt(),
              totalWeightKg: (activeMap['totalWeightKg'] as num?)?.toDouble(),
              updatedAt: activeMap['updatedAt']?.toString(),
            )
          : null,
      earnings: DashboardEarningsSummary(
        configured: earningsMap['configured'] == true,
        currency: (earningsMap['currency'] ?? 'INR').toString(),
        todayEarnings: (earningsMap['todayEarnings'] as num?)?.toDouble(),
        weeklyEarnings: (earningsMap['weeklyEarnings'] as num?)?.toDouble(),
        availableBalance: (earningsMap['availableBalance'] as num?)?.toDouble(),
        settlementStatus: earningsMap['settlementStatus']?.toString(),
        unavailableReason: earningsMap['unavailableReason']?.toString(),
      ),
      performance: DashboardPerformanceSummary(
        completedDeliveries:
            (perfMap['completedDeliveries'] as num?)?.toInt() ?? 0,
        deliverySuccessRate:
            (perfMap['deliverySuccessRate'] as num?)?.toDouble(),
        acceptanceRate: (perfMap['acceptanceRate'] as num?)?.toDouble(),
        customerRating: (perfMap['customerRating'] as num?)?.toDouble(),
      ),
      recentActivity: activityRaw
          .whereType<Map<String, dynamic>>()
          .map(_parseActivity)
          .toList(),
      alerts:
          alertsRaw.whereType<Map<String, dynamic>>().map(_parseAlert).toList(),
      unreadNotificationsCount:
          (data['unreadNotificationsCount'] as num?)?.toInt() ?? 0,
      syncedAt: (data['syncedAt'] ?? '').toString(),
    );
  }

  static DashboardAvailabilityState parseAvailability(
      Map<String, dynamic> json) {
    return DashboardAvailabilityState(
      status: PartnerAvailabilityStatus.fromWire(json['status']?.toString()),
      isOnline: json['isOnline'] == true,
      canGoOnline: json['canGoOnline'] == true,
      canGoOffline: json['canGoOffline'] == true,
      blockedReason: json['blockedReason']?.toString(),
      updatedAt: json['updatedAt']?.toString(),
    );
  }

  static DashboardActivityItem _parseActivity(Map<String, dynamic> json) {
    return DashboardActivityItem(
      shipmentId: (json['shipmentId'] ?? '').toString(),
      vendorOrderId: (json['vendorOrderId'] ?? '').toString(),
      orderNumber: (json['orderNumber'] ?? '').toString(),
      status: (json['status'] ?? '').toString(),
      pickupWarehouseName: (json['pickupWarehouseName'] ?? '').toString(),
      dropArea: (json['dropArea'] ?? '').toString(),
      packageCount: (json['packageCount'] as num?)?.toInt(),
      totalWeightKg: (json['totalWeightKg'] as num?)?.toDouble(),
      updatedAt: json['updatedAt']?.toString(),
    );
  }

  static DashboardAlertItem _parseAlert(Map<String, dynamic> json) {
    return DashboardAlertItem(
      id: (json['id'] ?? '').toString(),
      type: (json['type'] ?? 'SYSTEM').toString(),
      title: (json['title'] ?? '').toString(),
      message: (json['message'] ?? '').toString(),
      severity: (json['severity'] ?? 'INFO').toString(),
      read: json['read'] == true,
      createdAt: (json['createdAt'] ?? '').toString(),
    );
  }
}
