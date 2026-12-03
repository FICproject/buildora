import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';
import 'package:equatable/equatable.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';
import '../../../../core/errors/app_exception.dart';
import '../../../../core/errors/error_mapper.dart';
import '../../../../core/socket/socket_service.dart';
import '../../../../shared/providers/core_providers.dart';
import '../../../dashboard/presentation/providers/dashboard_providers.dart';
import '../../../delivery_requests/domain/entities/delivery_request_entities.dart';
import '../../../delivery_requests/presentation/providers/delivery_requests_providers.dart';
import '../../../pickup/presentation/providers/pickup_providers.dart';
import '../../data/datasources/customer_delivery_remote_datasource.dart';
import '../../data/repositories/customer_delivery_repository_impl.dart';
import '../../domain/entities/customer_delivery_entities.dart';
import '../../domain/repositories/customer_delivery_repository.dart';

final customerDeliveryRemoteDataSourceProvider =
    Provider<CustomerDeliveryRemoteDataSource>((ref) {
  return CustomerDeliveryRemoteDataSource(ref.watch(apiClientProvider));
});

final customerDeliveryRepositoryProvider =
    Provider<CustomerDeliveryRepository>((ref) {
  return CustomerDeliveryRepositoryImpl(
    ref.watch(customerDeliveryRemoteDataSourceProvider),
  );
});

final customerDeliveryEnableSocketProvider = Provider<bool>((ref) => true);

class CustomerDeliveryState extends Equatable {
  final bool isLoading;
  final bool isRefreshing;
  final bool isMarkingOutForDelivery;
  final bool isVerifyingOtp;
  final bool isUploadingPodPhoto;
  final bool isUploadingFailureEvidence;
  final bool isConfirmingDelivery;
  final bool isSubmittingFailure;
  final DeliveryRequestEntity? assignment;
  final String recipientName;
  final String otpInput;
  final String deliveryNotes;
  final PodEvidenceUploadResult? podPhotoEvidence;
  final Uint8List? podPhotoPreviewBytes;
  final Uint8List? signaturePngBytes;
  final List<PodEvidenceUploadResult> failureEvidences;
  final SocketConnectionState socketState;
  final String? errorMessage;
  final String? actionErrorMessage;
  final String? actionSuccessMessage;

  const CustomerDeliveryState({
    this.isLoading = false,
    this.isRefreshing = false,
    this.isMarkingOutForDelivery = false,
    this.isVerifyingOtp = false,
    this.isUploadingPodPhoto = false,
    this.isUploadingFailureEvidence = false,
    this.isConfirmingDelivery = false,
    this.isSubmittingFailure = false,
    this.assignment,
    this.recipientName = '',
    this.otpInput = '',
    this.deliveryNotes = '',
    this.podPhotoEvidence,
    this.podPhotoPreviewBytes,
    this.signaturePngBytes,
    this.failureEvidences = const [],
    this.socketState = SocketConnectionState.disconnected,
    this.errorMessage,
    this.actionErrorMessage,
    this.actionSuccessMessage,
  });

  bool get canConfirmDelivery {
    final a = assignment;
    if (a == null || !a.isPickedUp || a.isDelivered || a.isDeliveryFailed) {
      return false;
    }
    if (a.requestStatus == DeliveryRequestStatus.cancelled) return false;
    final hasRecipient = recipientName.trim().isNotEmpty ||
        !a.podCapabilities.recipientNameRequired;
    final otpSatisfied = !a.deliveryVerification.otpRequired ||
        a.deliveryVerification.otpVerified ||
        RegExp(r'^\d{4}$').hasMatch(otpInput.trim());
    final photoSatisfied =
        !a.podCapabilities.photoRequired || podPhotoEvidence != null;
    final sigSatisfied =
        !a.podCapabilities.signatureRequired || signaturePngBytes != null;
    return hasRecipient && otpSatisfied && photoSatisfied && sigSatisfied;
  }

  CustomerDeliveryState copyWith({
    bool? isLoading,
    bool? isRefreshing,
    bool? isMarkingOutForDelivery,
    bool? isVerifyingOtp,
    bool? isUploadingPodPhoto,
    bool? isUploadingFailureEvidence,
    bool? isConfirmingDelivery,
    bool? isSubmittingFailure,
    DeliveryRequestEntity? assignment,
    bool clearAssignment = false,
    String? recipientName,
    String? otpInput,
    String? deliveryNotes,
    PodEvidenceUploadResult? podPhotoEvidence,
    bool clearPodPhoto = false,
    Uint8List? podPhotoPreviewBytes,
    Uint8List? signaturePngBytes,
    bool clearSignature = false,
    List<PodEvidenceUploadResult>? failureEvidences,
    SocketConnectionState? socketState,
    String? errorMessage,
    bool clearError = false,
    String? actionErrorMessage,
    String? actionSuccessMessage,
    bool clearActionMessages = false,
  }) {
    return CustomerDeliveryState(
      isLoading: isLoading ?? this.isLoading,
      isRefreshing: isRefreshing ?? this.isRefreshing,
      isMarkingOutForDelivery:
          isMarkingOutForDelivery ?? this.isMarkingOutForDelivery,
      isVerifyingOtp: isVerifyingOtp ?? this.isVerifyingOtp,
      isUploadingPodPhoto: isUploadingPodPhoto ?? this.isUploadingPodPhoto,
      isUploadingFailureEvidence:
          isUploadingFailureEvidence ?? this.isUploadingFailureEvidence,
      isConfirmingDelivery: isConfirmingDelivery ?? this.isConfirmingDelivery,
      isSubmittingFailure: isSubmittingFailure ?? this.isSubmittingFailure,
      assignment: clearAssignment ? null : (assignment ?? this.assignment),
      recipientName: recipientName ?? this.recipientName,
      otpInput: otpInput ?? this.otpInput,
      deliveryNotes: deliveryNotes ?? this.deliveryNotes,
      podPhotoEvidence:
          clearPodPhoto ? null : (podPhotoEvidence ?? this.podPhotoEvidence),
      podPhotoPreviewBytes: clearPodPhoto
          ? null
          : (podPhotoPreviewBytes ?? this.podPhotoPreviewBytes),
      signaturePngBytes:
          clearSignature ? null : (signaturePngBytes ?? this.signaturePngBytes),
      failureEvidences: failureEvidences ?? this.failureEvidences,
      socketState: socketState ?? this.socketState,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
      actionErrorMessage: clearActionMessages
          ? null
          : (actionErrorMessage ?? this.actionErrorMessage),
      actionSuccessMessage: clearActionMessages
          ? null
          : (actionSuccessMessage ?? this.actionSuccessMessage),
    );
  }

  @override
  List<Object?> get props => [
        isLoading,
        isRefreshing,
        isMarkingOutForDelivery,
        isVerifyingOtp,
        isUploadingPodPhoto,
        isUploadingFailureEvidence,
        isConfirmingDelivery,
        isSubmittingFailure,
        assignment,
        recipientName,
        otpInput,
        deliveryNotes,
        podPhotoEvidence,
        podPhotoPreviewBytes,
        signaturePngBytes,
        failureEvidences,
        socketState,
        errorMessage,
        actionErrorMessage,
        actionSuccessMessage,
      ];
}

class CustomerDeliveryController extends Notifier<CustomerDeliveryState> {
  StreamSubscription<SocketConnectionState>? _socketStateSub;
  SocketService? _attachedSocket;
  bool _socketHandlersAttached = false;
  bool _wasDisconnected = false;
  String? _targetId;
  String? _activeConfirmIdempotencyKey;

  static const _subscribedEvents = <String>[
    'delivery.assignment.updated',
    'delivery.request.cancelled',
    'delivery.partner.assigned',
    'order.status.updated',
  ];

  @override
  CustomerDeliveryState build() {
    ref.listen(authSessionProvider, (prev, next) {
      final loggedOut = !next.isAuthenticated;
      final switchedPartner = prev?.partnerId != null &&
          next.partnerId != null &&
          prev!.partnerId != next.partnerId;
      if (loggedOut || switchedPartner) {
        _detachSocketListeners();
        ref.read(socketServiceProvider).disconnect();
        _targetId = null;
        _activeConfirmIdempotencyKey = null;
        state = const CustomerDeliveryState();
      }
    });

    ref.onDispose(_detachSocketListeners);
    return const CustomerDeliveryState();
  }

  Future<void> initialize({String? vendorOrderId}) async {
    final auth = ref.read(authSessionProvider);
    if (!auth.isAuthenticated || (auth.partnerId ?? '').isEmpty) return;

    final cleanId = vendorOrderId?.trim();
    final isNewTarget = cleanId != null &&
        cleanId.isNotEmpty &&
        cleanId != state.assignment?.vendorOrderId;
    _targetId = (cleanId != null && cleanId.isNotEmpty) ? cleanId : _targetId;
    if (isNewTarget) {
      _activeConfirmIdempotencyKey = null;
    }

    state = state.copyWith(
      isLoading: state.assignment == null || isNewTarget,
      clearError: true,
      clearActionMessages: true,
      recipientName: isNewTarget ? '' : state.recipientName,
      otpInput: isNewTarget ? '' : state.otpInput,
      deliveryNotes: isNewTarget ? '' : state.deliveryNotes,
      clearPodPhoto: isNewTarget,
      clearSignature: isNewTarget,
      failureEvidences: isNewTarget ? const [] : state.failureEvidences,
    );

    await _loadAssignment();
    if (!ref.mounted) return;
    await _ensureSocketConnected();
  }

  Future<void> refreshDelivery({bool silent = false}) async {
    final auth = ref.read(authSessionProvider);
    if (!auth.isAuthenticated || state.isRefreshing) return;
    state = state.copyWith(isRefreshing: true, clearError: !silent);
    await _loadAssignment();
    if (!ref.mounted) return;
    state = state.copyWith(isRefreshing: false);
  }

  Future<void> _loadAssignment() async {
    try {
      final repo = ref.read(customerDeliveryRepositoryProvider);
      DeliveryRequestEntity? next;
      if (_targetId != null && _targetId!.isNotEmpty) {
        next = await repo.fetchAssignmentDetail(_targetId!);
      } else {
        final active = await repo.fetchActiveAssignments();
        if (active.isNotEmpty) {
          next = active.first;
          _targetId = next.vendorOrderId;
        }
      }
      if (!ref.mounted) return;
      state = state.copyWith(
        isLoading: false,
        assignment: next,
        clearAssignment: next == null,
        recipientName: state.recipientName.isEmpty
            ? (next?.delivery.recipientName ?? next?.delivery.contactName ?? '')
            : state.recipientName,
        clearError: true,
      );
    } on ForbiddenException catch (e) {
      if (!ref.mounted) return;
      state = state.copyWith(isLoading: false, errorMessage: e.message);
      await ref.read(authSessionProvider.notifier).restoreSession();
    } catch (e) {
      if (!ref.mounted) return;
      state = state.copyWith(
        isLoading: false,
        errorMessage: ErrorMapper.toSafeUserMessage(e),
      );
    }
  }

  void setRecipientName(String val) {
    state = state.copyWith(recipientName: val, clearActionMessages: true);
  }

  void setOtpInput(String val) {
    state = state.copyWith(otpInput: val, clearActionMessages: true);
  }

  void setDeliveryNotes(String val) {
    state = state.copyWith(deliveryNotes: val, clearActionMessages: true);
  }

  void clearPodPhoto() {
    state = state.copyWith(clearPodPhoto: true, clearActionMessages: true);
  }

  void setSignaturePngBytes(Uint8List bytes) {
    state = state.copyWith(
      signaturePngBytes: bytes,
      clearActionMessages: true,
    );
  }

  void clearSignature() {
    state = state.copyWith(clearSignature: true, clearActionMessages: true);
  }

  Future<void> launchNavigation() async {
    final a = state.assignment;
    if (a == null) return;
    final launched = await ref
        .read(pickupNavigationServiceProvider)
        .launchDestinationNavigation(a.delivery);
    if (!ref.mounted) return;
    if (!launched) {
      state = state.copyWith(
        clearActionMessages: true,
        actionErrorMessage:
            'Could not open a maps application on this device. Follow the displayed customer delivery address.',
      );
    }
  }

  Future<void> callCustomerContact() async {
    final phone = state.assignment?.delivery.contactPhone;
    if (phone == null || phone.trim().isEmpty) {
      state = state.copyWith(
        clearActionMessages: true,
        actionErrorMessage:
            'Customer contact number is unavailable for this delivery.',
      );
      return;
    }
    final called = await ref
        .read(pickupNavigationServiceProvider)
        .callCustomerContact(phone);
    if (!ref.mounted) return;
    if (!called) {
      state = state.copyWith(
        clearActionMessages: true,
        actionErrorMessage: 'Unable to open device phone dialer.',
      );
    }
  }

  Future<void> markOutForDelivery() async {
    final a = state.assignment;
    if (a == null || state.isMarkingOutForDelivery) return;
    state = state.copyWith(
      isMarkingOutForDelivery: true,
      clearActionMessages: true,
    );
    try {
      final updated =
          await ref.read(customerDeliveryRepositoryProvider).markOutForDelivery(
                orderNumber: a.orderNumber,
                vendorOrderId: a.vendorOrderId,
                location: a.delivery.area,
              );
      if (!ref.mounted) return;
      state = state.copyWith(
        isMarkingOutForDelivery: false,
        assignment: updated,
        actionSuccessMessage:
            'Status updated to Out for Delivery. Customer notified with handover OTP.',
      );
      _syncOtherProviders();
    } catch (e) {
      if (!ref.mounted) return;
      state = state.copyWith(
        isMarkingOutForDelivery: false,
        actionErrorMessage: ErrorMapper.toSafeUserMessage(e),
      );
      await _loadAssignment();
    }
  }

  Future<bool> verifyOtp() async {
    final a = state.assignment;
    if (a == null || state.isVerifyingOtp) return false;
    state = state.copyWith(isVerifyingOtp: true, clearActionMessages: true);
    try {
      final updated =
          await ref.read(customerDeliveryRepositoryProvider).verifyDeliveryOtp(
                orderNumber: a.orderNumber,
                vendorOrderId: a.vendorOrderId,
                otp: state.otpInput,
              );
      if (!ref.mounted) return false;
      state = state.copyWith(
        isVerifyingOtp: false,
        assignment: updated,
        actionSuccessMessage:
            'Customer handover OTP verified by server. Complete POD and confirm delivery.',
      );
      return true;
    } catch (e) {
      if (!ref.mounted) return false;
      state = state.copyWith(
        isVerifyingOtp: false,
        actionErrorMessage: ErrorMapper.toSafeUserMessage(e),
      );
      await _loadAssignment();
      return false;
    }
  }

  Future<bool> uploadPodPhoto({
    required List<int> bytes,
    required String fileName,
  }) async {
    final a = state.assignment;
    if (a == null || state.isUploadingPodPhoto) return false;
    state =
        state.copyWith(isUploadingPodPhoto: true, clearActionMessages: true);
    try {
      final res =
          await ref.read(customerDeliveryRepositoryProvider).uploadPodEvidence(
                orderNumber: a.orderNumber,
                vendorOrderId: a.vendorOrderId,
                bytes: bytes,
                fileName: fileName,
              );
      if (!ref.mounted) return false;
      state = state.copyWith(
        isUploadingPodPhoto: false,
        podPhotoEvidence: res,
        podPhotoPreviewBytes: Uint8List.fromList(bytes),
        actionSuccessMessage:
            'Delivery photo (${res.fileName}) uploaded securely.',
      );
      return true;
    } catch (e) {
      if (!ref.mounted) return false;
      state = state.copyWith(
        isUploadingPodPhoto: false,
        actionErrorMessage: ErrorMapper.toSafeUserMessage(e),
      );
      return false;
    }
  }

  Future<bool> uploadFailureEvidence({
    required List<int> bytes,
    required String fileName,
  }) async {
    final a = state.assignment;
    if (a == null || state.isUploadingFailureEvidence) return false;
    state = state.copyWith(
      isUploadingFailureEvidence: true,
      clearActionMessages: true,
    );
    try {
      final res =
          await ref.read(customerDeliveryRepositoryProvider).uploadPodEvidence(
                orderNumber: a.orderNumber,
                vendorOrderId: a.vendorOrderId,
                bytes: bytes,
                fileName: fileName,
              );
      if (!ref.mounted) return false;
      state = state.copyWith(
        isUploadingFailureEvidence: false,
        failureEvidences: [...state.failureEvidences, res],
      );
      return true;
    } catch (e) {
      if (!ref.mounted) return false;
      state = state.copyWith(
        isUploadingFailureEvidence: false,
        actionErrorMessage: ErrorMapper.toSafeUserMessage(e),
      );
      return false;
    }
  }

  Future<bool> confirmDelivery() async {
    final a = state.assignment;
    if (a == null || state.isConfirmingDelivery || !state.canConfirmDelivery) {
      return false;
    }
    _activeConfirmIdempotencyKey ??= const Uuid().v4();

    String? sigDataUrl;
    final sigBytes = state.signaturePngBytes;
    if (sigBytes != null && sigBytes.isNotEmpty) {
      sigDataUrl = 'data:image/png;base64,${base64Encode(sigBytes)}';
    }

    state = state.copyWith(
      isConfirmingDelivery: true,
      clearActionMessages: true,
    );
    try {
      final updated =
          await ref.read(customerDeliveryRepositoryProvider).confirmDelivery(
                orderNumber: a.orderNumber,
                vendorOrderId: a.vendorOrderId,
                otp: state.otpInput.trim().isNotEmpty
                    ? state.otpInput.trim()
                    : null,
                recipientName: state.recipientName,
                evidenceId: state.podPhotoEvidence?.id,
                proofOfDeliveryUrl: state.podPhotoEvidence?.evidenceUrl,
                signatureDataUrl: sigDataUrl,
                notes: state.deliveryNotes,
                idempotencyKey: _activeConfirmIdempotencyKey!,
              );
      if (!ref.mounted) return false;
      _activeConfirmIdempotencyKey = null;
      state = state.copyWith(
        isConfirmingDelivery: false,
        assignment: updated,
        actionSuccessMessage:
            'Delivery confirmed! Customer, Vendor, and Admin have been updated.',
      );
      _syncOtherProviders();
      return true;
    } catch (e) {
      if (!ref.mounted) return false;
      state = state.copyWith(
        isConfirmingDelivery: false,
        actionErrorMessage: ErrorMapper.toSafeUserMessage(e),
      );
      await _loadAssignment();
      return false;
    }
  }

  Future<bool> reportFailedDelivery({
    required FailedDeliveryCategory category,
    required String description,
  }) async {
    final a = state.assignment;
    if (a == null || state.isSubmittingFailure) return false;
    state = state.copyWith(
      isSubmittingFailure: true,
      clearActionMessages: true,
    );
    try {
      final updated = await ref
          .read(customerDeliveryRepositoryProvider)
          .reportFailedDelivery(
            orderNumber: a.orderNumber,
            vendorOrderId: a.vendorOrderId,
            category: category,
            description: description,
            evidenceIds: state.failureEvidences.map((e) => e.id).toList(),
            location: a.delivery.area,
            idempotencyKey: const Uuid().v4(),
          );
      if (!ref.mounted) return false;
      state = state.copyWith(
        isSubmittingFailure: false,
        assignment: updated,
        failureEvidences: const [],
        actionSuccessMessage:
            'Failed delivery report logged for Admin coordination. Order was NOT cancelled.',
      );
      _syncOtherProviders();
      return true;
    } catch (e) {
      if (!ref.mounted) return false;
      state = state.copyWith(
        isSubmittingFailure: false,
        actionErrorMessage: ErrorMapper.toSafeUserMessage(e),
      );
      await _loadAssignment();
      return false;
    }
  }

  void _syncOtherProviders() {
    ref
        .read(deliveryRequestsControllerProvider.notifier)
        .refreshRequests(silent: true);
    ref
        .read(dashboardControllerProvider.notifier)
        .refreshDashboard(silent: true);
  }

  Future<void> _ensureSocketConnected() async {
    if (!ref.read(customerDeliveryEnableSocketProvider)) return;
    final token = await ref.read(tokenStorageProvider).getAccessToken();
    if (!ref.mounted || token == null || token.trim().isEmpty) return;

    final socket = ref.read(socketServiceProvider);
    _attachedSocket ??= socket;
    _socketStateSub ??= socket.stateStream.listen((connState) {
      if (!ref.mounted) return;
      state = state.copyWith(socketState: connState);
      if (connState == SocketConnectionState.disconnected ||
          connState == SocketConnectionState.reconnecting) {
        _wasDisconnected = true;
      } else if (connState == SocketConnectionState.connected &&
          _wasDisconnected) {
        _wasDisconnected = false;
        refreshDelivery(silent: true);
      }
    });

    if (!_socketHandlersAttached) {
      _socketHandlersAttached = true;
      for (final ev in _subscribedEvents) {
        socket.on(ev, _handleRealtimeEvent);
      }
    }

    if (socket.currentState == SocketConnectionState.disconnected ||
        socket.currentState == SocketConnectionState.error) {
      socket.connect(authToken: token);
    } else {
      state = state.copyWith(socketState: socket.currentState);
    }
  }

  void _handleRealtimeEvent(dynamic payload) {
    if (!ref.mounted) return;
    if (payload is Map) {
      final voId = payload['vendorOrderId']?.toString();
      if (voId != null && _targetId != null && voId != _targetId) {
        return;
      }
    }
    refreshDelivery(silent: true);
  }

  void _detachSocketListeners() {
    _socketStateSub?.cancel();
    _socketStateSub = null;
    if (_socketHandlersAttached && _attachedSocket != null) {
      for (final ev in _subscribedEvents) {
        _attachedSocket!.off(ev, _handleRealtimeEvent);
      }
    }
    _socketHandlersAttached = false;
    _attachedSocket = null;
    _wasDisconnected = false;
  }
}

final customerDeliveryControllerProvider =
    NotifierProvider<CustomerDeliveryController, CustomerDeliveryState>(
  CustomerDeliveryController.new,
);
