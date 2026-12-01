/// Standard API response envelope matching backend `{ success, data, meta, message }`.
class ApiResponse<T> {
  final bool success;
  final T? data;
  final String? message;
  final PaginationMeta? meta;

  const ApiResponse({
    required this.success,
    this.data,
    this.message,
    this.meta,
  });

  factory ApiResponse.fromJson(
    dynamic raw, {
    required T Function(dynamic json) parser,
  }) {
    if (raw is Map<String, dynamic>) {
      final hasData = raw.containsKey('data');
      final rawData = hasData ? raw['data'] : raw;
      return ApiResponse<T>(
        success: raw['success'] as bool? ?? true,
        data: rawData != null ? parser(rawData) : null,
        message: raw['message'] as String?,
        meta: raw['meta'] is Map<String, dynamic>
            ? PaginationMeta.fromJson(raw['meta'] as Map<String, dynamic>)
            : null,
      );
    }
    return ApiResponse<T>(
      success: true,
      data: raw != null ? parser(raw) : null,
    );
  }
}

class PaginationMeta {
  final int total;
  final int page;
  final int limit;
  final int totalPages;

  const PaginationMeta({
    required this.total,
    required this.page,
    required this.limit,
    required this.totalPages,
  });

  factory PaginationMeta.fromJson(Map<String, dynamic> json) {
    return PaginationMeta(
      total: (json['total'] as num?)?.toInt() ?? 0,
      page: (json['page'] as num?)?.toInt() ?? 1,
      limit: (json['limit'] as num?)?.toInt() ?? 24,
      totalPages: (json['totalPages'] as num?)?.toInt() ?? 1,
    );
  }

  bool get hasMore => page < totalPages;
}
