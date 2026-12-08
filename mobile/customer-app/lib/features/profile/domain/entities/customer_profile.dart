import 'package:equatable/equatable.dart';
import '../../../membership/domain/entities/membership_entities.dart';

/// Synchronized Customer Profile entity (`/api/v1/customer/profile`).
class CustomerProfileEntity extends Equatable {
  final String id;
  final String name;
  final String phone;
  final String email;
  final String avatarUrl;
  final bool isPhoneVerified;
  final bool isEmailVerified;
  final bool? isVerifiedContractor;
  final String gstin;
  final String businessName;
  final double walletBalance;
  final int rewardPoints;
  final String status;
  final String? createdAt;
  final MembershipStatusSummary membership;

  const CustomerProfileEntity({
    required this.id,
    required this.name,
    required this.phone,
    this.email = '',
    this.avatarUrl = '',
    this.isPhoneVerified = true,
    this.isEmailVerified = false,
    this.isVerifiedContractor,
    this.gstin = '',
    this.businessName = '',
    this.walletBalance = 0,
    this.rewardPoints = 0,
    this.status = 'ACTIVE',
    this.createdAt,
    this.membership = const MembershipStatusSummary(),
  });

  String get firstName {
    final parts = name.trim().split(RegExp(r'\s+'));
    return parts.isNotEmpty ? parts.first : '';
  }

  String get lastName {
    final parts = name.trim().split(RegExp(r'\s+'));
    if (parts.length <= 1) return '';
    return parts.sublist(1).join(' ');
  }

  String get initials {
    final parts =
        name.trim().split(RegExp(r'\s+')).where((e) => e.isNotEmpty).toList();
    if (parts.isEmpty) return 'B';
    if (parts.length == 1) return parts.first[0].toUpperCase();
    return '${parts.first[0]}${parts.last[0]}'.toUpperCase();
  }

  /// Only show Verified Contractor status when explicitly confirmed by backend
  /// OR when active business GSTIN contractor credentials are verified on record.
  bool get hasVerifiedContractorStatus {
    if (isVerifiedContractor != null) return isVerifiedContractor!;
    return status.toUpperCase() == 'ACTIVE' &&
        isPhoneVerified &&
        businessName.trim().isNotEmpty &&
        gstin.trim().isNotEmpty;
  }

  CustomerProfileEntity copyWith({
    String? id,
    String? name,
    String? phone,
    String? email,
    String? avatarUrl,
    bool? isPhoneVerified,
    bool? isEmailVerified,
    bool? isVerifiedContractor,
    String? gstin,
    String? businessName,
    double? walletBalance,
    int? rewardPoints,
    String? status,
    String? createdAt,
    MembershipStatusSummary? membership,
  }) {
    return CustomerProfileEntity(
      id: id ?? this.id,
      name: name ?? this.name,
      phone: phone ?? this.phone,
      email: email ?? this.email,
      avatarUrl: avatarUrl ?? this.avatarUrl,
      isPhoneVerified: isPhoneVerified ?? this.isPhoneVerified,
      isEmailVerified: isEmailVerified ?? this.isEmailVerified,
      isVerifiedContractor: isVerifiedContractor ?? this.isVerifiedContractor,
      gstin: gstin ?? this.gstin,
      businessName: businessName ?? this.businessName,
      walletBalance: walletBalance ?? this.walletBalance,
      rewardPoints: rewardPoints ?? this.rewardPoints,
      status: status ?? this.status,
      createdAt: createdAt ?? this.createdAt,
      membership: membership ?? this.membership,
    );
  }

  @override
  List<Object?> get props => [
        id,
        name,
        phone,
        email,
        avatarUrl,
        isPhoneVerified,
        isEmailVerified,
        isVerifiedContractor,
        gstin,
        businessName,
        walletBalance,
        rewardPoints,
        status,
        createdAt,
        membership,
      ];
}
