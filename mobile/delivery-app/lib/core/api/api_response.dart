/// Envelope matching existing BUILDORA NestJS responses:
/// `{ success: boolean, data: T, message?: string, count?: number, meta?: {...} }`.
class ApiResponse<T> {
  final bool success;
  final T? data;
  final String? message;
  final int? count;
  final Map<String, dynamic>? meta;

  const ApiResponse({
    required this.success,
    this.data,
    this.message,
    this.count,
    this.meta,
  });

  factory ApiResponse.fromJson(
    dynamic raw,
    T Function(dynamic json)? decoder,
  ) {
    if (raw is Map<String, dynamic>) {
      final hasDataKey = raw.containsKey('data');
      final payload = hasDataKey ? raw['data'] : raw;
      return ApiResponse<T>(
        success: raw['success'] != false,
        data: decoder != null && payload != null
            ? decoder(payload)
            : payload as T?,
        message: raw['message']?.toString(),
        count: (raw['count'] as num?)?.toInt(),
        meta: raw['meta'] is Map<String, dynamic>
            ? raw['meta'] as Map<String, dynamic>
            : null,
      );
    }

    return ApiResponse<T>(
      success: true,
      data: decoder != null && raw != null ? decoder(raw) : raw as T?,
    );
  }
}
