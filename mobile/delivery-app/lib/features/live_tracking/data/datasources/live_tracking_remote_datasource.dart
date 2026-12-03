import 'package:dio/dio.dart';
import '../../../../core/api/api_client.dart';
import '../../../../core/api/api_endpoints.dart';
import '../../../../core/errors/app_exception.dart';
import '../../../../core/errors/error_mapper.dart';
import '../../../delivery_requests/data/models/delivery_request_models.dart';
import '../../../delivery_requests/domain/entities/delivery_request_entities.dart';
import '../../domain/entities/live_tracking_entities.dart';

class LiveTrackingRemoteDataSource {
  final ApiClient _apiClient;

  const LiveTrackingRemoteDataSource(this._apiClient);

  Future<ActiveLocationSessionSnapshot> fetchActiveTrackingSession() async {
    try {
      final res =
          await _apiClient.dio.get<dynamic>(ApiEndpoints.locationActive);
      final map = _asMap(res.data);
      final assignMap = map['activeAssignment'] is Map<String, dynamic>
          ? map['activeAssignment'] as Map<String, dynamic>
          : const <String, dynamic>{};
      final rawLoc = map['liveLocation'];
      PartnerLiveLocation? liveLoc;
      if (rawLoc is Map<String, dynamic>) {
        final lat = _toDouble(rawLoc['latitude'] ?? rawLoc['lat']);
        final lng = _toDouble(rawLoc['longitude'] ?? rawLoc['lng']);
        if (lat != null && lng != null) {
          liveLoc = PartnerLiveLocation(
            latitude: lat,
            longitude: lng,
            accuracyMeters: _toDouble(rawLoc['accuracyMeters']),
            heading: _toDouble(rawLoc['heading']),
            speedMps: _toDouble(rawLoc['speedMps']),
            recordedAt: rawLoc['recordedAt']?.toString(),
            serverReceivedAt: rawLoc['serverReceivedAt']?.toString(),
          );
        }
      }
      return ActiveLocationSessionSnapshot(
        trackingAuthorized: map['trackingAuthorized'] == true,
        reason: map['reason']?.toString(),
        vendorOrderId: assignMap['vendorOrderId']?.toString(),
        orderNumber: assignMap['orderNumber']?.toString(),
        shipmentId: assignMap['shipmentId']?.toString(),
        shipmentStatus: assignMap['shipmentStatus']?.toString(),
        liveLocation: liveLoc,
      );
    } on DioException catch (e) {
      throw ErrorMapper.fromDioException(e);
    }
  }

  Future<List<DeliveryRequestEntity>> fetchActiveAssignments() async {
    try {
      final res =
          await _apiClient.dio.get<dynamic>(ApiEndpoints.activeAssignments);
      final map = _asMap(res.data);
      final rawList = map['data'];
      if (rawList is! List) return const [];
      return rawList
          .whereType<Map<String, dynamic>>()
          .map(DeliveryRequestPayloadParser.parseItem)
          .toList();
    } on DioException catch (e) {
      throw ErrorMapper.fromDioException(e);
    }
  }

  Future<DeliveryRequestEntity> fetchAssignmentDetail(String id) async {
    try {
      final res = await _apiClient.dio
          .get<dynamic>(ApiEndpoints.deliveryRequestDetail(id));
      return DeliveryRequestPayloadParser.parseSingle(_asMap(res.data));
    } on DioException catch (e) {
      throw ErrorMapper.fromDioException(e);
    }
  }

  Future<LocationPingAck> pushLocationUpdate({
    required LiveLocationFix fix,
    String? vendorOrderId,
    String? orderNumber,
  }) async {
    if (!fix.isValid) {
      throw const ValidationException('Invalid GPS coordinates rejected.');
    }
    try {
      final res = await _apiClient.dio.post<dynamic>(
        ApiEndpoints.locationUpdate,
        data: {
          'lat': fix.latitude,
          'lng': fix.longitude,
          if (fix.accuracyMeters != null) 'accuracyMeters': fix.accuracyMeters,
          if (fix.heading != null) 'heading': fix.heading,
          if (fix.speedMps != null) 'speedMps': fix.speedMps,
          'recordedAt': fix.recordedAt.toUtc().toIso8601String(),
          if (vendorOrderId != null && vendorOrderId.isNotEmpty)
            'vendorOrderId': vendorOrderId,
          if (orderNumber != null && orderNumber.isNotEmpty)
            'activeOrderId': orderNumber,
        },
      );
      final map = _asMap(res.data);
      final rawLoc = map['liveLocation'];
      final serverReceivedAt = rawLoc is Map<String, dynamic>
          ? rawLoc['serverReceivedAt']?.toString()
          : null;
      return LocationPingAck(
        accepted: map['accepted'] != false,
        reason: map['reason']?.toString(),
        serverReceivedAt: serverReceivedAt,
      );
    } on DioException catch (e) {
      throw ErrorMapper.fromDioException(e);
    }
  }

  Future<void> stopTracking({
    String? vendorOrderId,
    String? orderNumber,
    String? reason,
  }) async {
    try {
      await _apiClient.dio.post<dynamic>(
        ApiEndpoints.locationStop,
        data: {
          if (vendorOrderId != null && vendorOrderId.isNotEmpty)
            'vendorOrderId': vendorOrderId,
          if (orderNumber != null && orderNumber.isNotEmpty)
            'orderNumber': orderNumber,
          if (reason != null && reason.isNotEmpty) 'reason': reason,
        },
      );
    } on DioException catch (e) {
      throw ErrorMapper.fromDioException(e);
    }
  }

  Map<String, dynamic> _asMap(dynamic raw) {
    if (raw is Map<String, dynamic>) return raw;
    throw const InvalidResponseException('Unexpected response payload format.');
  }

  double? _toDouble(dynamic raw) {
    if (raw is double) return raw;
    if (raw is num) return raw.toDouble();
    return double.tryParse(raw?.toString() ?? '');
  }
}
