import 'dart:async';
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
import '../../data/datasources/pickup_remote_datasource.dart';
import '../../data/repositories/pickup_repository_impl.dart';
import '../../data/services/pickup_navigation_service.dart';
import '../../domain/entities/pickup_entities.dart';
import '../../domain/repositories/pickup_repository.dart';

final pickupNavigationServiceProvider =
    Provider<PickupNavigationService>((ref) {
  return const PickupNavigationService();
});

final pickupRemoteDataSourceProvider = Provider<PickupRemoteDataSource>((ref) {
  return PickupRemoteDataSource(ref.watch(apiClientProvider));
});

final pickupRepositoryProvider = Provider<PickupRepository>((ref) {
  return PickupRepositoryImpl(ref.watch(pickupRemoteDataSourceProvider));
});

final pickupEnableSocketProvider = Provider<bool>((ref) => true);

class PickupState extends Equatable {
  final bool isLoading;
  final bool isRefreshing;
  final bool isMarkingArrival;
  final bool isUploadingEvidence;
  final bool isSubmittingIssue;
  final bool isConfirmingPickup;
  final DeliveryRequestEntity? assignment;
  final Set<String> checkedItemKeys;
  final bool packageCountVerified;
  final List<PickupEvidenceUploadResult> uploadedEvidences;
  final SocketConnectionState socketState;
  final String? errorMessage;
  final String? actionErrorMessage;
  final String? actionSuccessMessage;

  const PickupState({
    this.isLoading = false,
    this.isRefreshing = false,
    this.isMarkingArrival = false,
    this.isUploadingEvidence = false,
    this.isSubmittingIssue = false,
    this.isConfirmingPickup = false,
    this.assignment,
    this.checkedItemKeys = const <String>{},
    this.packageCountVerified = false,
    this.uploadedEvidences = const [],
    this.socketState = SocketConnectionState.disconnected,
    this.errorMessage,
    this.actionErrorMessage,
    this.actionSuccessMessage,
  });

  bool get isChecklistComplete {
    final a = assignment;
    if (a == null) return false;
    final allItemsChecked = a.items.every((it) {
      final k = it.sku.isNotEmpty ? it.sku : '${it.productId}:${it.name}';
      return checkedItemKeys.contains(k);
    });
    return allItemsChecked && packageCountVerified;
  }

  PickupState copyWith({
    bool? isLoading,
    bool? isRefreshing,
    bool? isMarkingArrival,
    bool? isUploadingEvidence,
    bool? isSubmittingIssue,
    bool? isConfirmingPickup,
    DeliveryRequestEntity? assignment,
    bool clearAssignment = false,
    Set<String>? checkedItemKeys,
    bool? packageCountVerified,
    List<PickupEvidenceUploadResult>? uploadedEvidences,
    SocketConnectionState? socketState,
    String? errorMessage,
    bool clearError = false,
    String? actionErrorMessage,
    String? actionSuccessMessage,
    bool clearActionMessages = false,
  }) {
    return PickupState(
      isLoading: isLoading ?? this.isLoading,
      isRefreshing: isRefreshing ?? this.isRefreshing,
      isMarkingArrival: isMarkingArrival ?? this.isMarkingArrival,
      isUploadingEvidence: isUploadingEvidence ?? this.isUploadingEvidence,
      isSubmittingIssue: isSubmittingIssue ?? this.isSubmittingIssue,
      isConfirmingPickup: isConfirmingPickup ?? this.isConfirmingPickup,
      assignment: clearAssignment ? null : (assignment ?? this.assignment),
      checkedItemKeys: checkedItemKeys ?? this.checkedItemKeys,
      packageCountVerified: packageCountVerified ?? this.packageCountVerified,
      uploadedEvidences: uploadedEvidences ?? this.uploadedEvidences,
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
        isMarkingArrival,
        isUploadingEvidence,
        isSubmittingIssue,
        isConfirmingPickup,
        assignment,
        checkedItemKeys,
        packageCountVerified,
        uploadedEvidences,
        socketState,
        errorMessage,
        actionErrorMessage,
        actionSuccessMessage,
      ];
}

class PickupController extends Notifier<PickupState> {
  StreamSubscription<SocketConnectionState>? _socketStateSub;
  SocketService? _attachedSocket;
  bool _socketHandlersAttached = false;
  bool _wasDisconnected = false;
  String? _targetId;

  static const _subscribedEvents = <String>[
    'delivery.assignment.updated',
    'delivery.request.cancelled',
    'delivery.partner.assigned',
    'order.status.updated',
  ];

  @override
  PickupState build() {
    ref.listen(authSessionProvider, (prev, next) {
      final loggedOut = !next.isAuthenticated;
      final switchedPartner = prev?.partnerId != null &&
          next.partnerId != null &&
          prev!.partnerId != next.partnerId;
      if (loggedOut || switchedPartner) {
        _detachSocketListeners();
        ref.read(socketServiceProvider).disconnect();
        _targetId = null;
        state = const PickupState();
      }
    });

    ref.onDispose(_detachSocketListeners);
    return const PickupState();
  }

  String itemKeyFor(DeliveryRequestItem it) =>
      it.sku.isNotEmpty ? it.sku : '${it.productId}:${it.name}';

  Future<void> initialize({String? vendorOrderId}) async {
    final auth = ref.read(authSessionProvider);
    if (!auth.isAuthenticated || (auth.partnerId ?? '').isEmpty) return;

    final cleanId = vendorOrderId?.trim();
    final isNewTarget = cleanId != null &&
        cleanId.isNotEmpty &&
        cleanId != state.assignment?.vendorOrderId;
    _targetId = (cleanId != null && cleanId.isNotEmpty) ? cleanId : _targetId;

    state = state.copyWith(
      isLoading: state.assignment == null || isNewTarget,
      clearError: true,
      clearActionMessages: true,
      checkedItemKeys: isNewTarget ? <String>{} : state.checkedItemKeys,
      packageCountVerified: isNewTarget ? false : state.packageCountVerified,
      uploadedEvidences: isNewTarget ? const [] : state.uploadedEvidences,
    );

    await _loadAssignment();
    if (!ref.mounted) return;
    await _ensureSocketConnected();
  }

  Future<void> refreshPickup({bool silent = false}) async {
    final auth = ref.read(authSessionProvider);
    if (!auth.isAuthenticated || state.isRefreshing) return;
    state = state.copyWith(isRefreshing: true, clearError: !silent);
    await _loadAssignment();
    if (!ref.mounted) return;
    state = state.copyWith(isRefreshing: false);
  }

  Future<void> _loadAssignment() async {
    try {
      final repo = ref.read(pickupRepositoryProvider);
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

  void toggleChecklistItem(String key) {
    if (state.assignment?.isPickedUp == true) return;
    final next = Set<String>.from(state.checkedItemKeys);
    if (next.contains(key)) {
      next.remove(key);
    } else {
      next.add(key);
    }
    state = state.copyWith(checkedItemKeys: next, clearActionMessages: true);
  }

  void togglePackageCountVerified() {
    if (state.assignment?.isPickedUp == true) return;
    state = state.copyWith(
      packageCountVerified: !state.packageCountVerified,
      clearActionMessages: true,
    );
  }

  Future<bool> launchNavigation() async {
    final a = state.assignment;
    if (a == null) return false;
    final launched = await ref
        .read(pickupNavigationServiceProvider)
        .launchPickupNavigation(a.pickup);
    if (!ref.mounted) return launched;
    if (!launched) {
      state = state.copyWith(
        actionErrorMessage:
            'External maps app is unavailable on this device. Follow the displayed warehouse address.',
      );
    }
    return launched;
  }

  Future<bool> callVendorContact() async {
    final phone = state.assignment?.pickup.contactPhone;
    if (phone == null || state.assignment?.pickup.contactMasked == true) {
      return false;
    }
    final called = await ref
        .read(pickupNavigationServiceProvider)
        .callVendorContact(phone);
    if (!ref.mounted) return called;
    if (!called) {
      state = state.copyWith(
        actionErrorMessage: 'Unable to open phone dialer for $phone.',
      );
    }
    return called;
  }

  Future<bool> markArrived() async {
    final a = state.assignment;
    if (a == null || state.isMarkingArrival) return false;
    if (a.requestStatus == DeliveryRequestStatus.cancelled) {
      state = state.copyWith(
        actionErrorMessage: 'Cannot mark arrival on a cancelled assignment.',
      );
      return false;
    }

    state = state.copyWith(isMarkingArrival: true, clearActionMessages: true);
    try {
      final (lat, lng) = await ref
          .read(pickupNavigationServiceProvider)
          .readForegroundCoordinatesIfPermitted();
      if (!ref.mounted) return false;

      final updated =
          await ref.read(pickupRepositoryProvider).markArrivedAtPickup(
                orderNumber: a.orderNumber,
                vendorOrderId: a.vendorOrderId,
                lat: lat,
                lng: lng,
              );
      if (!ref.mounted) return true;
      state = state.copyWith(
        isMarkingArrival: false,
        assignment: updated,
        actionSuccessMessage:
            'Arrival at ${updated.pickup.warehouseName} confirmed.',
      );
      return true;
    } catch (e) {
      if (!ref.mounted) return false;
      state = state.copyWith(
        isMarkingArrival: false,
        actionErrorMessage: ErrorMapper.toSafeUserMessage(e),
      );
      if (e is ConflictException || e is ForbiddenException) {
        await refreshPickup(silent: true);
      }
      return false;
    }
  }

  Future<bool> uploadEvidence({
    required List<int> bytes,
    required String fileName,
  }) async {
    final a = state.assignment;
    if (a == null || state.isUploadingEvidence) return false;

    state =
        state.copyWith(isUploadingEvidence: true, clearActionMessages: true);
    try {
      final uploaded =
          await ref.read(pickupRepositoryProvider).uploadPickupEvidence(
                orderNumber: a.orderNumber,
                vendorOrderId: a.vendorOrderId,
                bytes: bytes,
                fileName: fileName,
              );
      if (!ref.mounted) return true;
      state = state.copyWith(
        isUploadingEvidence: false,
        uploadedEvidences: [...state.uploadedEvidences, uploaded],
        actionSuccessMessage: 'Evidence "${uploaded.fileName}" attached.',
      );
      return true;
    } catch (e) {
      if (!ref.mounted) return false;
      state = state.copyWith(
        isUploadingEvidence: false,
        actionErrorMessage: ErrorMapper.toSafeUserMessage(e),
      );
      return false;
    }
  }

  void removeAttachedEvidence(String evidenceId) {
    state = state.copyWith(
      uploadedEvidences:
          state.uploadedEvidences.where((e) => e.id != evidenceId).toList(),
    );
  }

  Future<bool> reportIssue({
    required PickupIssueCategory category,
    required String description,
  }) async {
    final a = state.assignment;
    if (a == null || state.isSubmittingIssue) return false;

    state = state.copyWith(isSubmittingIssue: true, clearActionMessages: true);
    try {
      final updated =
          await ref.read(pickupRepositoryProvider).reportPickupIssue(
                orderNumber: a.orderNumber,
                vendorOrderId: a.vendorOrderId,
                category: category,
                description: description,
                evidenceIds: state.uploadedEvidences.map((e) => e.id).toList(),
                idempotencyKey: const Uuid().v4(),
              );
      if (!ref.mounted) return true;
      state = state.copyWith(
        isSubmittingIssue: false,
        assignment: updated,
        uploadedEvidences: const [],
        actionSuccessMessage:
            'Pickup discrepancy reported to Dispatch & Vendor without cancelling the order.',
      );
      return true;
    } catch (e) {
      if (!ref.mounted) return false;
      state = state.copyWith(
        isSubmittingIssue: false,
        actionErrorMessage: ErrorMapper.toSafeUserMessage(e),
      );
      if (e is ConflictException) {
        await refreshPickup(silent: true);
      }
      return false;
    }
  }

  Future<bool> confirmPickup({String? note}) async {
    final a = state.assignment;
    if (a == null || state.isConfirmingPickup) return false;

    if (a.isPickedUp) {
      state = state.copyWith(
        actionErrorMessage: 'Goods pickup has already been confirmed.',
      );
      return false;
    }
    if (a.requestStatus == DeliveryRequestStatus.cancelled) {
      state = state.copyWith(
        actionErrorMessage: 'Cannot confirm pickup for a cancelled assignment.',
      );
      return false;
    }
    if (!state.isChecklistComplete) {
      state = state.copyWith(
        actionErrorMessage:
            'Please verify every ordered item and package count before confirming pickup.',
      );
      return false;
    }

    state = state.copyWith(isConfirmingPickup: true, clearActionMessages: true);
    try {
      final updated =
          await ref.read(pickupRepositoryProvider).confirmGoodsPickup(
                orderNumber: a.orderNumber,
                vendorOrderId: a.vendorOrderId,
                verifiedItemSkus: state.checkedItemKeys.toList(),
                packageCountVerified: state.packageCountVerified,
                note: note,
              );
      if (!ref.mounted) return true;
      state = state.copyWith(
        isConfirmingPickup: false,
        assignment: updated,
        actionSuccessMessage:
            'Goods pickup confirmed for #${updated.orderNumber}. Vendor, Customer, and Admin synced.',
      );
      await Future.wait([
        ref
            .read(dashboardControllerProvider.notifier)
            .refreshDashboard(silent: true),
        ref
            .read(deliveryRequestsControllerProvider.notifier)
            .refreshRequests(silent: true),
      ]);
      return true;
    } catch (e) {
      if (!ref.mounted) return false;
      state = state.copyWith(
        isConfirmingPickup: false,
        actionErrorMessage: ErrorMapper.toSafeUserMessage(e),
      );
      if (e is ConflictException || e is ForbiddenException) {
        await refreshPickup(silent: true);
      }
      return false;
    }
  }

  Future<void> _ensureSocketConnected() async {
    if (!ref.mounted || !ref.read(pickupEnableSocketProvider)) return;
    final socket = ref.read(socketServiceProvider);
    _attachSocketListeners(socket);

    if (socket.currentState == SocketConnectionState.disconnected ||
        socket.currentState == SocketConnectionState.error) {
      final token = await ref.read(tokenStorageProvider).getAccessToken();
      if (!ref.mounted) return;
      if (token != null && token.isNotEmpty) {
        socket.connect(authToken: token);
      }
    }
  }

  void _attachSocketListeners(SocketService socket) {
    if (_socketHandlersAttached) return;
    _socketHandlersAttached = true;
    _attachedSocket = socket;

    _socketStateSub = socket.stateStream.listen((nextState) {
      if (!ref.mounted) return;
      final prevDisconnected = _wasDisconnected;
      _wasDisconnected = nextState == SocketConnectionState.disconnected ||
          nextState == SocketConnectionState.error ||
          nextState == SocketConnectionState.reconnecting;

      state = state.copyWith(socketState: nextState);
      if (prevDisconnected && nextState == SocketConnectionState.connected) {
        unawaited(refreshPickup(silent: true));
      }
    });

    for (final evt in _subscribedEvents) {
      socket.on(evt, _onRealtimeEvent);
    }
  }

  void _onRealtimeEvent(dynamic data) {
    if (!ref.mounted || data is! Map) return;
    final map = Map<String, dynamic>.from(data);
    final auth = ref.read(authSessionProvider);
    final eventPartnerId = map['partnerId']?.toString();
    if (eventPartnerId != null &&
        eventPartnerId.isNotEmpty &&
        auth.partnerId != null &&
        eventPartnerId != auth.partnerId) {
      return;
    }
    unawaited(refreshPickup(silent: true));
  }

  void _detachSocketListeners() {
    _socketStateSub?.cancel();
    _socketStateSub = null;
    if (_attachedSocket != null) {
      for (final evt in _subscribedEvents) {
        _attachedSocket!.off(evt, _onRealtimeEvent);
      }
    }
    _attachedSocket = null;
    _socketHandlersAttached = false;
    _wasDisconnected = false;
  }
}

final pickupControllerProvider =
    NotifierProvider<PickupController, PickupState>(
  PickupController.new,
);
