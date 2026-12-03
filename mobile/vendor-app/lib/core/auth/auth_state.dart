import 'dart:convert';

import 'package:equatable/equatable.dart';

/// Authentication lifecycle state for the vendor mobile session.
enum AuthStatus {
  unknown,
  unauthenticated,
  authenticated,
}

/// Vendor account approval and lifecycle states matching `apps/vendor-web` & NestJS backend.
enum VendorAccountStatus {
  draft,
  pendingReview,
  needsChanges,
  approved,
  rejected,
  suspended,
  disabled;

  /// Parses backend string values verified in `vendor.controller.ts` (`getVendorRedirectUrl`).
  static VendorAccountStatus fromBackend(String? raw) {
    final normalized = (raw ?? '').trim().toUpperCase();
    return switch (normalized) {
      'APPROVED' || 'ACTIVE' => VendorAccountStatus.approved,
      'REJECTED' => VendorAccountStatus.rejected,
      'SUSPENDED' => VendorAccountStatus.suspended,
      'DISABLED' || 'DEACTIVATED' => VendorAccountStatus.disabled,
      'RESUBMISSION_REQUIRED' ||
      'NEEDS_CHANGES' ||
      'CHANGES_REQUESTED' =>
        VendorAccountStatus.needsChanges,
      'PENDING' ||
      'PENDING_REVIEW' ||
      'UNDER_REVIEW' ||
      'SUBMITTED' ||
      'PENDING_ADMIN_APPROVAL' =>
        VendorAccountStatus.pendingReview,
      _ => VendorAccountStatus.draft,
    };
  }

  String get displayLabel => switch (this) {
        VendorAccountStatus.draft => 'Draft',
        VendorAccountStatus.pendingReview => 'Under Review',
        VendorAccountStatus.needsChanges => 'Resubmission Required',
        VendorAccountStatus.approved => 'Approved',
        VendorAccountStatus.rejected => 'Rejected',
        VendorAccountStatus.suspended => 'Suspended',
        VendorAccountStatus.disabled => 'Disabled',
      };

  bool get isOperational => this == VendorAccountStatus.approved;
  bool get isRestricted =>
      this == VendorAccountStatus.suspended ||
      this == VendorAccountStatus.disabled;
  bool get isRejected => this == VendorAccountStatus.rejected;
  bool get isDraft => this == VendorAccountStatus.draft;
  bool get isAwaitingReview =>
      this == VendorAccountStatus.pendingReview ||
      this == VendorAccountStatus.needsChanges ||
      this == VendorAccountStatus.draft;
}

/// Validates structural claims on a vendor-issued JWT access token without modifying backend logic.
///
/// Ensures:
/// - Standard 3-segment JWT structure
/// - Non-empty `sub`
/// - `iss == 'buildora-60'` when issuer claim is present
/// - Rejects tokens explicitly carrying non-vendor `role` or `portal` claims (e.g. Customer/Admin/Delivery)
abstract final class VendorJwtInspector {
  static bool isValidVendorTokenClaims(String token) {
    final clean = token
        .replaceFirst(RegExp(r'^Bearer\s+', caseSensitive: false), '')
        .trim();
    final parts = clean.split('.');
    if (parts.length != 3) {
      return false;
    }

    try {
      final normalizedPayload = base64Url.normalize(parts[1]);
      final jsonStr = utf8.decode(base64Url.decode(normalizedPayload));
      final decoded = jsonDecode(jsonStr);
      if (decoded is! Map) {
        return false;
      }
      final claims = Map<String, dynamic>.from(decoded);
      final sub = claims['sub']?.toString().trim() ?? '';
      if (sub.isEmpty) {
        return false;
      }

      final iss = claims['iss']?.toString().trim();
      if (iss != null && iss.isNotEmpty && iss != 'buildora-60') {
        return false;
      }

      final role = claims['role']?.toString().trim().toUpperCase();
      if (role != null && role.isNotEmpty && !role.contains('VENDOR')) {
        return false;
      }

      final portal = claims['portal']?.toString().trim().toUpperCase();
      if (portal != null && portal.isNotEmpty && portal != 'VENDOR') {
        return false;
      }

      return true;
    } catch (_) {
      return false;
    }
  }

  /// Extracts JWT `exp` claim timestamp as UTC [DateTime] when present.
  static DateTime? tryReadExpiry(String token) {
    final clean = token
        .replaceFirst(RegExp(r'^Bearer\s+', caseSensitive: false), '')
        .trim();
    final parts = clean.split('.');
    if (parts.length != 3) return null;
    try {
      final normalizedPayload = base64Url.normalize(parts[1]);
      final jsonStr = utf8.decode(base64Url.decode(normalizedPayload));
      final decoded = jsonDecode(jsonStr);
      if (decoded is! Map) return null;
      final exp = decoded['exp'];
      if (exp is num) {
        return DateTime.fromMillisecondsSinceEpoch(
          exp.toInt() * 1000,
          isUtc: true,
        );
      }
      return null;
    } catch (_) {
      return null;
    }
  }
}

/// Authenticated vendor profile summary hydrated from backend login / `/vendor/auth/me`.
class VendorSessionSummary extends Equatable {
  const VendorSessionSummary({
    required this.vendorId,
    required this.tenantId,
    required this.accountStatus,
    this.rawStatus,
    this.applicationId,
    this.ownerName,
    this.businessName,
    this.storeName,
    this.email,
    this.phone,
    this.logoUrl,
    this.isEmailVerified = false,
    this.isPhoneVerified = false,
    this.onboardingCompleted = false,
    this.registrationStep = 1,
    this.rejectionReason,
    this.resubmissionReason,
    this.suspendedReason,
    this.submittedAt,
    this.approvedAt,
    this.redirectTo,
    this.businessInfo,
    this.warehouses = const <Map<String, dynamic>>[],
    this.kycDocuments = const <Map<String, dynamic>>[],
    this.kycDocumentRequests = const <Map<String, dynamic>>[],
    this.kycSummary,
    this.registrationData,
  });

  final String vendorId;
  final String tenantId;
  final VendorAccountStatus accountStatus;
  final String? rawStatus;
  final String? applicationId;
  final String? ownerName;
  final String? businessName;
  final String? storeName;
  final String? email;
  final String? phone;
  final String? logoUrl;
  final bool isEmailVerified;
  final bool isPhoneVerified;
  final bool onboardingCompleted;
  final int registrationStep;
  final String? rejectionReason;
  final String? resubmissionReason;
  final String? suspendedReason;
  final DateTime? submittedAt;
  final DateTime? approvedAt;
  final String? redirectTo;
  final Map<String, dynamic>? businessInfo;
  final List<Map<String, dynamic>> warehouses;
  final List<Map<String, dynamic>> kycDocuments;
  final List<Map<String, dynamic>> kycDocumentRequests;
  final Map<String, dynamic>? kycSummary;
  final Map<String, dynamic>? registrationData;

  factory VendorSessionSummary.fromJson(
    Map<String, dynamic> json, {
    required String fallbackTenantId,
    String? fallbackStatus,
    String? fallbackRedirectTo,
  }) {
    final rawVendor = json['vendor'] is Map
        ? Map<String, dynamic>.from(json['vendor'] as Map)
        : json;

    final businessInfo = rawVendor['businessInfo'] is Map
        ? Map<String, dynamic>.from(rawVendor['businessInfo'] as Map)
        : null;

    final regData = rawVendor['registrationData'] is Map
        ? Map<String, dynamic>.from(rawVendor['registrationData'] as Map)
        : null;

    final statusString = rawVendor['approvalStatus']?.toString() ??
        rawVendor['accountStatus']?.toString() ??
        rawVendor['status']?.toString() ??
        fallbackStatus;

    List<Map<String, dynamic>> parseMapList(Object? raw) {
      if (raw is! List) return const <Map<String, dynamic>>[];
      return raw
          .whereType<Map>()
          .map((item) => Map<String, dynamic>.from(item))
          .toList(growable: false);
    }

    DateTime? parseDate(Object? raw) {
      if (raw == null) return null;
      return DateTime.tryParse(raw.toString());
    }

    return VendorSessionSummary(
      vendorId: rawVendor['id']?.toString() ??
          rawVendor['_id']?.toString() ??
          rawVendor['vendorId']?.toString() ??
          '',
      tenantId: rawVendor['tenantId']?.toString() ?? fallbackTenantId,
      accountStatus: VendorAccountStatus.fromBackend(statusString),
      rawStatus: statusString?.toUpperCase(),
      applicationId: rawVendor['applicationId']?.toString(),
      ownerName: rawVendor['name']?.toString() ??
          businessInfo?['contactPerson']?.toString() ??
          regData?['ownerName']?.toString(),
      businessName: businessInfo?['businessName']?.toString() ??
          rawVendor['businessName']?.toString() ??
          regData?['legalBusinessName']?.toString(),
      storeName: rawVendor['storeName']?.toString() ??
          businessInfo?['storeName']?.toString() ??
          regData?['storeName']?.toString(),
      email: rawVendor['email']?.toString() ??
          businessInfo?['email']?.toString() ??
          regData?['email']?.toString(),
      phone: rawVendor['phone']?.toString() ??
          businessInfo?['phone']?.toString() ??
          regData?['phone']?.toString(),
      logoUrl: rawVendor['logoUrl']?.toString() ??
          businessInfo?['logoUrl']?.toString() ??
          regData?['logoUrl']?.toString(),
      isEmailVerified: rawVendor['isEmailVerified'] == true,
      isPhoneVerified: rawVendor['isPhoneVerified'] == true,
      onboardingCompleted: rawVendor['onboardingCompleted'] == true,
      registrationStep: (rawVendor['registrationStep'] as num?)?.toInt() ?? 1,
      rejectionReason: rawVendor['rejectionReason']?.toString(),
      resubmissionReason: rawVendor['resubmissionReason']?.toString(),
      suspendedReason: rawVendor['suspendedReason']?.toString(),
      submittedAt: parseDate(rawVendor['submittedAt']),
      approvedAt: parseDate(rawVendor['approvedAt']),
      redirectTo: fallbackRedirectTo ?? rawVendor['redirectTo']?.toString(),
      businessInfo: businessInfo,
      warehouses: parseMapList(rawVendor['warehouses']),
      kycDocuments: parseMapList(rawVendor['kycDocuments']),
      kycDocumentRequests: parseMapList(rawVendor['kycDocumentRequests']),
      kycSummary: rawVendor['kycSummary'] is Map
          ? Map<String, dynamic>.from(rawVendor['kycSummary'] as Map)
          : null,
      registrationData: regData,
    );
  }

  @override
  List<Object?> get props => <Object?>[
        vendorId,
        tenantId,
        accountStatus,
        rawStatus,
        applicationId,
        ownerName,
        businessName,
        storeName,
        email,
        phone,
        logoUrl,
        isEmailVerified,
        isPhoneVerified,
        onboardingCompleted,
        registrationStep,
        rejectionReason,
        resubmissionReason,
        suspendedReason,
        submittedAt,
        approvedAt,
        redirectTo,
      ];
}

/// Reactive Riverpod session state driving `GoRouter` guards and `SocketService`.
class AuthState extends Equatable {
  const AuthState({
    required this.status,
    this.vendor,
    this.errorMessage,
    this.isBusy = false,
  });

  const AuthState.unknown()
      : status = AuthStatus.unknown,
        vendor = null,
        errorMessage = null,
        isBusy = true;

  const AuthState.unauthenticated({this.errorMessage})
      : status = AuthStatus.unauthenticated,
        vendor = null,
        isBusy = false;

  const AuthState.authenticated(VendorSessionSummary this.vendor)
      : status = AuthStatus.authenticated,
        errorMessage = null,
        isBusy = false;

  final AuthStatus status;
  final VendorSessionSummary? vendor;
  final String? errorMessage;
  final bool isBusy;

  bool get isAuthenticated =>
      status == AuthStatus.authenticated && vendor != null;

  @override
  List<Object?> get props => <Object?>[status, vendor, errorMessage, isBusy];
}
