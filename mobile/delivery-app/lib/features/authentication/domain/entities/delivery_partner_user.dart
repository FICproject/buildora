import 'package:equatable/equatable.dart';
import '../../../../core/auth/auth_state.dart';

/// Canonical Delivery Partner account statuses aligned with NestJS `DeliveryPartnerProfileModel`.
enum DeliveryPartnerAccountStatus {
  kycPending,
  pendingVerification,
  approved,
  active,
  inactive,
  rejected,
  suspended,
}

DeliveryPartnerAccountStatus parseDeliveryPartnerStatus(String? raw) {
  switch ((raw ?? '').trim().toUpperCase()) {
    case 'APPROVED':
      return DeliveryPartnerAccountStatus.approved;
    case 'ACTIVE':
      return DeliveryPartnerAccountStatus.active;
    case 'INACTIVE':
      return DeliveryPartnerAccountStatus.inactive;
    case 'PENDING_VERIFICATION':
      return DeliveryPartnerAccountStatus.pendingVerification;
    case 'REJECTED':
      return DeliveryPartnerAccountStatus.rejected;
    case 'SUSPENDED':
      return DeliveryPartnerAccountStatus.suspended;
    case 'KYC_PENDING':
    default:
      return DeliveryPartnerAccountStatus.kycPending;
  }
}

String deliveryPartnerStatusToWire(DeliveryPartnerAccountStatus status) {
  return switch (status) {
    DeliveryPartnerAccountStatus.kycPending => 'KYC_PENDING',
    DeliveryPartnerAccountStatus.pendingVerification => 'PENDING_VERIFICATION',
    DeliveryPartnerAccountStatus.approved => 'APPROVED',
    DeliveryPartnerAccountStatus.active => 'ACTIVE',
    DeliveryPartnerAccountStatus.inactive => 'INACTIVE',
    DeliveryPartnerAccountStatus.rejected => 'REJECTED',
    DeliveryPartnerAccountStatus.suspended => 'SUSPENDED',
  };
}

/// Authenticated BUILDORA 60 Delivery Partner entity.
class DeliveryPartnerUser extends Equatable {
  final String id;
  final String tenantId;
  final String fullName;
  final String phone;
  final String? email;
  final String city;
  final String state;
  final String pincode;
  final String? referralCode;
  final String role;
  final DeliveryPartnerAccountStatus status;
  final String kycStatus;
  final String? rejectionReason;
  final String? suspensionReason;
  final bool isPhoneVerified;
  final bool termsAccepted;
  final String? lastLoginAt;
  final String? createdAt;

  const DeliveryPartnerUser({
    required this.id,
    required this.tenantId,
    required this.fullName,
    required this.phone,
    this.email,
    required this.city,
    required this.state,
    required this.pincode,
    this.referralCode,
    required this.role,
    required this.status,
    required this.kycStatus,
    this.rejectionReason,
    this.suspensionReason,
    required this.isPhoneVerified,
    required this.termsAccepted,
    this.lastLoginAt,
    this.createdAt,
  });

  bool get isDeliveryPartnerRole => role == 'DELIVERY_PARTNER';

  bool get canOperateDeliveries =>
      status == DeliveryPartnerAccountStatus.approved ||
      status == DeliveryPartnerAccountStatus.active;

  AuthStatus toAuthStatus() {
    if (!isDeliveryPartnerRole || id.isEmpty) {
      return AuthStatus.unauthenticated;
    }
    return switch (status) {
      DeliveryPartnerAccountStatus.approved ||
      DeliveryPartnerAccountStatus.active =>
        AuthStatus.authenticated,
      DeliveryPartnerAccountStatus.kycPending ||
      DeliveryPartnerAccountStatus.pendingVerification =>
        AuthStatus.pendingVerification,
      DeliveryPartnerAccountStatus.rejected => AuthStatus.rejected,
      DeliveryPartnerAccountStatus.inactive ||
      DeliveryPartnerAccountStatus.suspended =>
        AuthStatus.suspended,
    };
  }

  String get accountStatusCode => deliveryPartnerStatusToWire(status);

  @override
  List<Object?> get props => [
        id,
        tenantId,
        fullName,
        phone,
        email,
        city,
        state,
        pincode,
        referralCode,
        role,
        status,
        kycStatus,
        rejectionReason,
        suspensionReason,
        isPhoneVerified,
        termsAccepted,
        lastLoginAt,
        createdAt,
      ];
}
