import 'dart:async';
import 'dart:typed_data';

import 'package:equatable/equatable.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../app/app_providers.dart';
import '../../../../core/errors/app_exception.dart';
import '../../../../core/socket/socket_events.dart';
import '../../data/kyc_file_picker.dart';
import '../../data/models/kyc_models.dart';

class KycStatusState extends Equatable {
  const KycStatusState({
    this.snapshot,
    this.documents = const <KycDocumentRecord>[],
    this.isLoading = false,
    this.isResubmitting = false,
    this.isUploadingReplacement = false,
    this.uploadProgress = 0,
    this.loadingHistoryDocIds = const <String>{},
    this.errorMessage,
    this.successMessage,
  });

  final KycRegistrationStatusSnapshot? snapshot;
  final List<KycDocumentRecord> documents;
  final bool isLoading;
  final bool isResubmitting;
  final bool isUploadingReplacement;
  final double uploadProgress;
  final Set<String> loadingHistoryDocIds;
  final String? errorMessage;
  final String? successMessage;

  List<KycDocumentRequest> get requests =>
      snapshot?.kycDocumentRequests ?? const <KycDocumentRequest>[];

  KycSummary? get summary => snapshot?.kycSummary;

  KycStatusState copyWith({
    KycRegistrationStatusSnapshot? snapshot,
    List<KycDocumentRecord>? documents,
    bool? isLoading,
    bool? isResubmitting,
    bool? isUploadingReplacement,
    double? uploadProgress,
    Set<String>? loadingHistoryDocIds,
    String? errorMessage,
    bool clearError = false,
    String? successMessage,
    bool clearSuccess = false,
  }) {
    return KycStatusState(
      snapshot: snapshot ?? this.snapshot,
      documents: documents ?? this.documents,
      isLoading: isLoading ?? this.isLoading,
      isResubmitting: isResubmitting ?? this.isResubmitting,
      isUploadingReplacement:
          isUploadingReplacement ?? this.isUploadingReplacement,
      uploadProgress: uploadProgress ?? this.uploadProgress,
      loadingHistoryDocIds: loadingHistoryDocIds ?? this.loadingHistoryDocIds,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
      successMessage:
          clearSuccess ? null : (successMessage ?? this.successMessage),
    );
  }

  @override
  List<Object?> get props => <Object?>[
        snapshot,
        documents,
        isLoading,
        isResubmitting,
        isUploadingReplacement,
        uploadProgress,
        loadingHistoryDocIds,
        errorMessage,
        successMessage,
      ];
}

class KycStatusController extends Notifier<KycStatusState> {
  StreamSubscription<SocketEventEnvelope>? _socketSub;
  bool _socketAttached = false;

  @override
  KycStatusState build() {
    if (!_socketAttached) {
      _socketAttached = true;
      _attachRealtimeListener();
      ref.onDispose(() {
        _socketSub?.cancel();
        _socketSub = null;
        _socketAttached = false;
      });
    }
    return const KycStatusState();
  }

  void _attachRealtimeListener() {
    try {
      final socket = ref.read(socketServiceProvider);
      _socketSub = socket.events.listen((SocketEventEnvelope event) {
        final name = event.eventName;
        if (name.startsWith('vendor.document.') ||
            name.startsWith('vendor.kyc.') ||
            name.startsWith('vendor.application.') ||
            name == SocketEvents.vendorApplicationApproved ||
            name == SocketEvents.vendorApplicationRejected ||
            name == SocketEvents.vendorDocumentReviewed ||
            name == SocketEvents.vendorKycRequestCreated) {
          refreshAll(refreshAuthProfile: true);
        }
      });
    } catch (_) {
      // Safe no-op in isolated provider tests without initialized socket overrides.
    }
  }

  Future<void> refreshAll({bool refreshAuthProfile = true}) async {
    state = state.copyWith(isLoading: true, clearError: true);
    try {
      final kycRepo = ref.read(kycRepositoryProvider);
      final futures = <Future<Object?>>[
        kycRepo.fetchRegistrationStatus(),
        kycRepo.fetchOwnKycDocuments(),
        if (refreshAuthProfile)
          ref.read(authSessionProvider.notifier).refreshVendorProfile(),
      ];
      final results = await Future.wait<Object?>(futures);
      final snapshot = results[0] as KycRegistrationStatusSnapshot;
      final docs = results[1] as List<KycDocumentRecord>;

      state = state.copyWith(
        snapshot: snapshot,
        documents: docs.isNotEmpty ? docs : snapshot.kycDocuments,
        isLoading: false,
      );
    } on AppException catch (error) {
      state = state.copyWith(
        isLoading: false,
        errorMessage: error.message,
      );
    } catch (_) {
      state = state.copyWith(
        isLoading: false,
        errorMessage: 'Unable to load latest KYC verification details.',
      );
    }
  }

  Future<KycDocumentRecord?> loadDocumentHistory(String docId) async {
    if (docId.isEmpty) return null;
    final nextLoading = Set<String>.from(state.loadingHistoryDocIds)
      ..add(docId);
    state = state.copyWith(loadingHistoryDocIds: nextLoading);

    try {
      final enriched =
          await ref.read(kycRepositoryProvider).fetchDocumentHistory(docId);
      final updatedDocs = state.documents
          .map((d) => d.id == docId ? enriched : d)
          .toList(growable: false);
      final doneLoading = Set<String>.from(state.loadingHistoryDocIds)
        ..remove(docId);
      state = state.copyWith(
        documents: updatedDocs,
        loadingHistoryDocIds: doneLoading,
      );
      return enriched;
    } on AppException catch (error) {
      final doneLoading = Set<String>.from(state.loadingHistoryDocIds)
        ..remove(docId);
      state = state.copyWith(
        loadingHistoryDocIds: doneLoading,
        errorMessage: error.message,
      );
      return null;
    } catch (_) {
      final doneLoading = Set<String>.from(state.loadingHistoryDocIds)
        ..remove(docId);
      state = state.copyWith(loadingHistoryDocIds: doneLoading);
      return null;
    }
  }

  Future<Uint8List> fetchPrivateDocumentBytes(
    String docId, {
    bool download = false,
  }) {
    return ref.read(kycRepositoryProvider).downloadDocumentBytes(
          docId,
          download: download,
        );
  }

  Future<bool> replaceOrFulfilDocument({
    required KycDocumentType type,
    required String title,
    String? docId,
    String? requestId,
    String? identificationNumber,
    PickedUploadFile? pickedFile,
  }) async {
    final file =
        pickedFile ?? await ref.read(kycFilePickerProvider).pickKycDocument();
    if (file == null) return false;

    state = state.copyWith(
      isUploadingReplacement: true,
      uploadProgress: 0.05,
      clearError: true,
      clearSuccess: true,
    );

    try {
      await ref.read(kycRepositoryProvider).replaceOrFulfilDocument(
            bytes: file.bytes,
            fileName: file.fileName,
            type: type,
            title: title,
            docId: docId,
            requestId: requestId,
            identificationNumber: identificationNumber,
            onProgress: (sent, total) {
              if (total > 0) {
                state = state.copyWith(
                  uploadProgress: (sent / total).clamp(0.05, 0.99),
                );
              }
            },
          );

      state = state.copyWith(
        isUploadingReplacement: false,
        uploadProgress: 1.0,
        successMessage: '$title submitted for compliance review.',
      );
      await refreshAll(refreshAuthProfile: true);
      return true;
    } on AppException catch (error) {
      state = state.copyWith(
        isUploadingReplacement: false,
        uploadProgress: 0,
        errorMessage: error.message,
      );
      return false;
    } catch (_) {
      state = state.copyWith(
        isUploadingReplacement: false,
        uploadProgress: 0,
        errorMessage: 'Document upload failed. Please try again.',
      );
      return false;
    }
  }

  Future<bool> resubmitApplication({String? notes}) async {
    state = state.copyWith(
      isResubmitting: true,
      clearError: true,
      clearSuccess: true,
    );
    try {
      final updatedVendor = await ref
          .read(kycRepositoryProvider)
          .resubmitApplication(notes: notes);
      await ref
          .read(authSessionProvider.notifier)
          .setAuthenticatedVendor(updatedVendor);
      await refreshAll(refreshAuthProfile: true);
      state = state.copyWith(
        isResubmitting: false,
        successMessage:
            'Application resubmitted for BUILDORA Admin verification.',
      );
      return true;
    } on AppException catch (error) {
      state = state.copyWith(
        isResubmitting: false,
        errorMessage: error.message,
      );
      return false;
    } catch (_) {
      state = state.copyWith(
        isResubmitting: false,
        errorMessage: 'Failed to resubmit application. Please try again.',
      );
      return false;
    }
  }
}

final kycStatusControllerProvider =
    NotifierProvider<KycStatusController, KycStatusState>(
  KycStatusController.new,
);
