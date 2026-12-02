/// Global constants aligned with BUILDORA 60 Vendor Website & NestJS backend.
abstract final class AppConstants {
  static const String appDisplayName = 'BUILDORA 60 Vendor';
  static const String portalHeaderValue = 'VENDOR';
  static const String tenantHeaderName = 'X-Tenant-ID';
  static const String authorizationHeaderName = 'Authorization';
  static const String bearerPrefix = 'Bearer ';

  /// Maximum upload file size enforced by `StorageService` (5 MB).
  static const int maxUploadFileSizeBytes = 5 * 1024 * 1024;

  /// Product image dimension bounds enforced by `StorageService`.
  static const int minProductImageDimensionPx = 200;
  static const int maxProductImageDimensionPx = 6000;

  /// Socket.IO namespace verified in `realtime.gateway.ts` & `realtime.ts`.
  static const String realtimeNamespace = '/realtime';

  /// Default TTL for Socket.IO event deduplication.
  static const Duration socketDedupTtl = Duration(seconds: 2);

  /// Max retry attempts for transient Render/proxy 502/503/504 responses.
  static const int maxTransientRetries = 3;
}
