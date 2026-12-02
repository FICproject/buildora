import 'dart:typed_data';
import 'package:equatable/equatable.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/errors/error_mapper.dart';
import '../../../../core/utils/validators.dart';
import '../../../../shared/providers/core_providers.dart';
import '../../data/datasources/kyc_remote_datasource.dart';
import '../../data/repositories/kyc_repository_impl.dart';
import '../../data/services/document_picker_service.dart';
import '../../domain/entities/kyc_entities.dart';
import '../../domain/repositories/kyc_repository.dart';

final documentPickerServiceProvider = Provider<DocumentPickerService>((ref) {
  return DocumentPickerService();
});

final kycRemoteDataSourceProvider = Provider<KycRemoteDataSource>((ref) {
  return KycRemoteDataSource(ref.watch(apiClientProvider));
});

final kycRepositoryProvider = Provider<KycRepository>((ref) {
  return KycRepositoryImpl(
    remote: ref.watch(kycRemoteDataSourceProvider),
    picker: ref.watch(documentPickerServiceProvider),
  );
});

class KycDraftFormValues extends Equatable {
  // Personal
  final String fullName;
  final String dateOfBirth;
  final String gender;
  final String residentialAddress;
  final String state;
  final String district;
  final String city;
  final String pincode;

  // Identity (typed locally before encrypted save/submit; never stored in SharedPreferences)
  final String aadhaarNumber;
  final String panNumber;

  // Driving Licence
  final String licenceNumber;
  final String licenceHolderName;
  final String licenceIssueDate;
  final String licenceExpiryDate;
  final String licenceCategory;

  // Vehicle
  final String vehicleType;
  final String vehicleRegistrationNumber;
  final String vehicleMakeModel;
  final String vehicleOwnershipType;

  // Bank
  final String bankAccountHolderName;
  final String bankName;
  final String bankAccountNumber;
  final String confirmBankAccountNumber;
  final String bankIfsc;
  final String bankAccountType;

  final bool termsAccepted;

  const KycDraftFormValues({
    this.fullName = '',
    this.dateOfBirth = '',
    this.gender = '',
    this.residentialAddress = '',
    this.state = '',
    this.district = '',
    this.city = '',
    this.pincode = '',
    this.aadhaarNumber = '',
    this.panNumber = '',
    this.licenceNumber = '',
    this.licenceHolderName = '',
    this.licenceIssueDate = '',
    this.licenceExpiryDate = '',
    this.licenceCategory = '',
    this.vehicleType = '',
    this.vehicleRegistrationNumber = '',
    this.vehicleMakeModel = '',
    this.vehicleOwnershipType = 'OWNED',
    this.bankAccountHolderName = '',
    this.bankName = '',
    this.bankAccountNumber = '',
    this.confirmBankAccountNumber = '',
    this.bankIfsc = '',
    this.bankAccountType = 'SAVINGS',
    this.termsAccepted = false,
  });

  factory KycDraftFormValues.fromSnapshot(KycStatusSnapshot s) {
    return KycDraftFormValues(
      fullName: s.personalInfo.fullName,
      dateOfBirth: s.personalInfo.dateOfBirth,
      gender: s.personalInfo.gender,
      residentialAddress: s.personalInfo.residentialAddress,
      state: s.personalInfo.state,
      district: s.personalInfo.district,
      city: s.personalInfo.city,
      pincode: s.personalInfo.pincode,
      licenceHolderName: s.drivingLicence.holderName.isNotEmpty
          ? s.drivingLicence.holderName
          : s.personalInfo.fullName,
      licenceIssueDate: s.drivingLicence.issueDate,
      licenceExpiryDate: s.drivingLicence.expiryDate,
      licenceCategory: s.drivingLicence.category,
      vehicleType: s.vehicleDetails.vehicleType,
      vehicleRegistrationNumber: s.vehicleDetails.registrationNumber,
      vehicleMakeModel: s.vehicleDetails.makeModel,
      vehicleOwnershipType: s.vehicleDetails.ownershipType,
      bankAccountHolderName: s.bankDetails.accountHolderName.isNotEmpty
          ? s.bankDetails.accountHolderName
          : s.personalInfo.fullName,
      bankName: s.bankDetails.bankName,
      bankIfsc: s.bankDetails.ifsc,
      bankAccountType: s.bankDetails.accountType,
      termsAccepted: s.termsAccepted,
    );
  }

  KycDraftFormValues copyWith({
    String? fullName,
    String? dateOfBirth,
    String? gender,
    String? residentialAddress,
    String? state,
    String? district,
    String? city,
    String? pincode,
    String? aadhaarNumber,
    String? panNumber,
    String? licenceNumber,
    String? licenceHolderName,
    String? licenceIssueDate,
    String? licenceExpiryDate,
    String? licenceCategory,
    String? vehicleType,
    String? vehicleRegistrationNumber,
    String? vehicleMakeModel,
    String? vehicleOwnershipType,
    String? bankAccountHolderName,
    String? bankName,
    String? bankAccountNumber,
    String? confirmBankAccountNumber,
    String? bankIfsc,
    String? bankAccountType,
    bool? termsAccepted,
  }) {
    return KycDraftFormValues(
      fullName: fullName ?? this.fullName,
      dateOfBirth: dateOfBirth ?? this.dateOfBirth,
      gender: gender ?? this.gender,
      residentialAddress: residentialAddress ?? this.residentialAddress,
      state: state ?? this.state,
      district: district ?? this.district,
      city: city ?? this.city,
      pincode: pincode ?? this.pincode,
      aadhaarNumber: aadhaarNumber ?? this.aadhaarNumber,
      panNumber: panNumber ?? this.panNumber,
      licenceNumber: licenceNumber ?? this.licenceNumber,
      licenceHolderName: licenceHolderName ?? this.licenceHolderName,
      licenceIssueDate: licenceIssueDate ?? this.licenceIssueDate,
      licenceExpiryDate: licenceExpiryDate ?? this.licenceExpiryDate,
      licenceCategory: licenceCategory ?? this.licenceCategory,
      vehicleType: vehicleType ?? this.vehicleType,
      vehicleRegistrationNumber:
          vehicleRegistrationNumber ?? this.vehicleRegistrationNumber,
      vehicleMakeModel: vehicleMakeModel ?? this.vehicleMakeModel,
      vehicleOwnershipType: vehicleOwnershipType ?? this.vehicleOwnershipType,
      bankAccountHolderName:
          bankAccountHolderName ?? this.bankAccountHolderName,
      bankName: bankName ?? this.bankName,
      bankAccountNumber: bankAccountNumber ?? this.bankAccountNumber,
      confirmBankAccountNumber:
          confirmBankAccountNumber ?? this.confirmBankAccountNumber,
      bankIfsc: bankIfsc ?? this.bankIfsc,
      bankAccountType: bankAccountType ?? this.bankAccountType,
      termsAccepted: termsAccepted ?? this.termsAccepted,
    );
  }

  @override
  List<Object?> get props => [
        fullName,
        dateOfBirth,
        gender,
        residentialAddress,
        state,
        district,
        city,
        pincode,
        aadhaarNumber,
        panNumber,
        licenceNumber,
        licenceHolderName,
        licenceIssueDate,
        licenceExpiryDate,
        licenceCategory,
        vehicleType,
        vehicleRegistrationNumber,
        vehicleMakeModel,
        vehicleOwnershipType,
        bankAccountHolderName,
        bankName,
        bankAccountNumber,
        confirmBankAccountNumber,
        bankIfsc,
        bankAccountType,
        termsAccepted,
      ];
}

class KycWorkflowState extends Equatable {
  final bool isLoading;
  final bool isSavingDraft;
  final bool isSubmitting;
  final bool showIntro;
  final int currentStep; // 0..5 across wizard steps
  final KycStatusSnapshot? snapshot;
  final KycDraftFormValues form;
  final Map<String, double> uploadProgress;
  final Map<String, String> uploadErrors;
  final Map<String, PickedDocumentFile> lastPickedForRetry;
  final String? errorMessage;
  final String? successMessage;

  const KycWorkflowState({
    this.isLoading = false,
    this.isSavingDraft = false,
    this.isSubmitting = false,
    this.showIntro = false,
    this.currentStep = 0,
    this.snapshot,
    this.form = const KycDraftFormValues(),
    this.uploadProgress = const {},
    this.uploadErrors = const {},
    this.lastPickedForRetry = const {},
    this.errorMessage,
    this.successMessage,
  });

  KycWorkflowState copyWith({
    bool? isLoading,
    bool? isSavingDraft,
    bool? isSubmitting,
    bool? showIntro,
    int? currentStep,
    KycStatusSnapshot? snapshot,
    KycDraftFormValues? form,
    Map<String, double>? uploadProgress,
    Map<String, String>? uploadErrors,
    Map<String, PickedDocumentFile>? lastPickedForRetry,
    String? errorMessage,
    bool clearError = false,
    String? successMessage,
    bool clearSuccess = false,
  }) {
    return KycWorkflowState(
      isLoading: isLoading ?? this.isLoading,
      isSavingDraft: isSavingDraft ?? this.isSavingDraft,
      isSubmitting: isSubmitting ?? this.isSubmitting,
      showIntro: showIntro ?? this.showIntro,
      currentStep: currentStep ?? this.currentStep,
      snapshot: snapshot ?? this.snapshot,
      form: form ?? this.form,
      uploadProgress: uploadProgress ?? this.uploadProgress,
      uploadErrors: uploadErrors ?? this.uploadErrors,
      lastPickedForRetry: lastPickedForRetry ?? this.lastPickedForRetry,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
      successMessage:
          clearSuccess ? null : (successMessage ?? this.successMessage),
    );
  }

  @override
  List<Object?> get props => [
        isLoading,
        isSavingDraft,
        isSubmitting,
        showIntro,
        currentStep,
        snapshot,
        form,
        uploadProgress,
        uploadErrors,
        errorMessage,
        successMessage,
      ];
}

class KycWorkflowController extends Notifier<KycWorkflowState> {
  @override
  KycWorkflowState build() {
    ref.listen(authSessionProvider, (prev, next) {
      final loggedOut = !next.hasActivePartnerSession;
      final switchedPartner = prev?.partnerId != null &&
          next.partnerId != null &&
          prev!.partnerId != next.partnerId;
      if (loggedOut || switchedPartner) {
        state = const KycWorkflowState();
      }
    });
    return const KycWorkflowState();
  }

  Future<void> loadKyc({bool forceShowWizard = false}) async {
    state =
        state.copyWith(isLoading: true, clearError: true, clearSuccess: true);
    try {
      final snap = await ref.read(kycRepositoryProvider).fetchKycStatus();
      _syncAuthFromSnapshot(snap);

      final shouldShowIntro = !forceShowWizard && snap.isNotStarted;
      final resumeStep = _resolveResumeStep(snap);

      state = state.copyWith(
        isLoading: false,
        snapshot: snap,
        form: KycDraftFormValues.fromSnapshot(snap),
        showIntro: shouldShowIntro,
        currentStep: resumeStep,
      );
    } catch (e) {
      state = state.copyWith(
        isLoading: false,
        errorMessage: ErrorMapper.toSafeUserMessage(e),
      );
    }
  }

  int _resolveResumeStep(KycStatusSnapshot s) {
    final reqs = s.requirements;
    if (s.canResubmit || s.kycStatus == 'RESUBMISSION_REQUIRED') {
      final rejected = s.documents.where((d) => d.isRejected).toList();
      if (rejected.any((d) =>
          d.docType.startsWith('AADHAAR') ||
          d.docType == 'PAN_CARD' ||
          d.docType == 'PROFILE_PHOTO')) {
        return 1;
      }
      if (reqs.drivingLicenceRequired &&
          rejected.any((d) => d.docType.startsWith('DRIVING_LICENCE'))) {
        return 2;
      }
      if (rejected.any((d) =>
          d.docType == 'VEHICLE_RC' ||
          d.docType == 'INSURANCE' ||
          d.docType == 'POLLUTION_CERTIFICATE')) {
        return 3;
      }
      if (reqs.bankDetailsRequired &&
          rejected.any((d) => d.docType == 'BANK_PROOF')) {
        return 4;
      }
      return 5;
    }

    if (s.personalInfo.dateOfBirth.isEmpty ||
        s.personalInfo.residentialAddress.isEmpty) {
      return 0;
    }
    if ((reqs.aadhaarFrontRequired && !s.identityInfo.hasAadhaar) ||
        (reqs.panRequired && !s.identityInfo.hasPan)) {
      return 1;
    }
    if (reqs.drivingLicenceRequired &&
        (!s.drivingLicence.hasLicenceNumber ||
            s.drivingLicence.expiryDate.isEmpty)) {
      return 2;
    }
    if (s.vehicleDetails.vehicleType.isEmpty ||
        s.vehicleDetails.registrationNumber.isEmpty) {
      return 3;
    }
    if (reqs.bankDetailsRequired &&
        (!s.bankDetails.hasAccountNumber || s.bankDetails.ifsc.isEmpty)) {
      return 4;
    }
    return 5;
  }

  void startVerificationFromIntro() {
    state = state.copyWith(showIntro: false, clearError: true);
  }

  void updateForm(KycDraftFormValues Function(KycDraftFormValues current) fn) {
    state = state.copyWith(
      form: fn(state.form),
      clearError: true,
      clearSuccess: true,
    );
  }

  void setStep(int step) {
    state = state.copyWith(
      currentStep: step.clamp(0, 5),
      clearError: true,
      clearSuccess: true,
    );
  }

  Future<bool> saveCurrentDraft({bool advanceToNextStep = false}) async {
    if (state.isSavingDraft || state.isSubmitting) return false;
    state = state.copyWith(
      isSavingDraft: true,
      clearError: true,
      clearSuccess: true,
    );
    try {
      final f = state.form;
      final payload = OnboardingUpsertPayload(
        mode: 'DRAFT',
        personalInfo: PartnerPersonalInfo(
          fullName: f.fullName,
          dateOfBirth: f.dateOfBirth,
          gender: f.gender,
          residentialAddress: f.residentialAddress,
          state: f.state,
          district: f.district,
          city: f.city,
          pincode: f.pincode,
        ),
        aadhaarNumber:
            f.aadhaarNumber.trim().isNotEmpty ? f.aadhaarNumber : null,
        panNumber: f.panNumber.trim().isNotEmpty ? f.panNumber : null,
        licenceNumber:
            f.licenceNumber.trim().isNotEmpty ? f.licenceNumber : null,
        licenceHolderName: f.licenceHolderName,
        licenceIssueDate: f.licenceIssueDate,
        licenceExpiryDate: f.licenceExpiryDate,
        licenceCategory: f.licenceCategory,
        vehicleType: f.vehicleType.trim().isNotEmpty ? f.vehicleType : null,
        vehicleRegistrationNumber: f.vehicleRegistrationNumber.trim().isNotEmpty
            ? f.vehicleRegistrationNumber
            : null,
        vehicleMakeModel: f.vehicleMakeModel,
        vehicleOwnershipType: f.vehicleOwnershipType,
        bankAccountHolderName: f.bankAccountHolderName,
        bankName: f.bankName.trim().isNotEmpty ? f.bankName : null,
        bankAccountNumber:
            f.bankAccountNumber.trim().isNotEmpty ? f.bankAccountNumber : null,
        bankIfsc: f.bankIfsc.trim().isNotEmpty ? f.bankIfsc : null,
        bankAccountType: f.bankAccountType,
        termsAccepted: f.termsAccepted,
      );

      final updated =
          await ref.read(kycRepositoryProvider).saveOrSubmitOnboarding(payload);
      _syncAuthFromSnapshot(updated);
      state = state.copyWith(
        isSavingDraft: false,
        snapshot: updated,
        form: KycDraftFormValues.fromSnapshot(updated).copyWith(
          // Preserve typed sensitive inputs only if still editing and not masked
          aadhaarNumber: '',
          panNumber: '',
          licenceNumber: '',
          bankAccountNumber: '',
          confirmBankAccountNumber: '',
        ),
        currentStep: advanceToNextStep
            ? (state.currentStep + 1).clamp(0, 5)
            : state.currentStep,
        successMessage: advanceToNextStep ? null : 'Draft saved securely.',
      );
      return true;
    } catch (e) {
      state = state.copyWith(
        isSavingDraft: false,
        errorMessage: ErrorMapper.toSafeUserMessage(e),
      );
      return false;
    }
  }

  Future<bool> pickAndUploadDocument({
    required String docType,
    required KycDocumentSource source,
    String? docNumber,
    String? requestId,
  }) async {
    final key = kycDocUploadKey(docType, requestId: requestId);
    state = state.copyWith(
      clearError: true,
      uploadErrors: Map<String, String>.from(state.uploadErrors)..remove(key),
    );
    try {
      final picked =
          await ref.read(documentPickerServiceProvider).pickDocument(source);
      if (picked == null) return false;
      return await uploadPickedDocument(
        docType: docType,
        file: picked,
        docNumber: docNumber,
        requestId: requestId,
      );
    } catch (e) {
      final errs = Map<String, String>.from(state.uploadErrors);
      errs[key] = ErrorMapper.toSafeUserMessage(e);
      state = state.copyWith(uploadErrors: errs);
      return false;
    }
  }

  Future<bool> uploadPickedDocument({
    required String docType,
    required PickedDocumentFile file,
    String? docNumber,
    String? requestId,
  }) async {
    final key = kycDocUploadKey(docType, requestId: requestId);
    final retryMap =
        Map<String, PickedDocumentFile>.from(state.lastPickedForRetry);
    retryMap[key] = file;

    final progressMap = Map<String, double>.from(state.uploadProgress);
    progressMap[key] = 0.05;

    final errMap = Map<String, String>.from(state.uploadErrors)..remove(key);

    state = state.copyWith(
      uploadProgress: progressMap,
      uploadErrors: errMap,
      lastPickedForRetry: retryMap,
      clearError: true,
    );

    try {
      final updated = await ref.read(kycRepositoryProvider).uploadDocument(
            docType: docType,
            file: file,
            docNumber: docNumber,
            requestId: requestId,
            limits: state.snapshot?.requirements.uploadLimits,
            onProgress: (p) {
              final next = Map<String, double>.from(state.uploadProgress);
              next[key] = p;
              state = state.copyWith(uploadProgress: next);
            },
          );

      final doneProgress = Map<String, double>.from(state.uploadProgress)
        ..remove(key);
      final doneRetry =
          Map<String, PickedDocumentFile>.from(state.lastPickedForRetry)
            ..remove(key);

      _syncAuthFromSnapshot(updated);
      state = state.copyWith(
        snapshot: updated,
        uploadProgress: doneProgress,
        lastPickedForRetry: doneRetry,
        successMessage: 'Document uploaded successfully.',
      );
      return true;
    } catch (e) {
      final failProgress = Map<String, double>.from(state.uploadProgress)
        ..remove(key);
      final failErrors = Map<String, String>.from(state.uploadErrors);
      failErrors[key] = ErrorMapper.toSafeUserMessage(e);
      state = state.copyWith(
        uploadProgress: failProgress,
        uploadErrors: failErrors,
      );
      return false;
    }
  }

  Future<bool> retryUpload(String docType, {String? requestId}) async {
    final key = kycDocUploadKey(docType, requestId: requestId);
    final file = state.lastPickedForRetry[key];
    if (file == null) return false;
    return uploadPickedDocument(
      docType: docType,
      file: file,
      requestId: requestId,
    );
  }

  Future<bool> removeDraftDocument(String docId) async {
    state = state.copyWith(clearError: true, clearSuccess: true);
    try {
      final updated =
          await ref.read(kycRepositoryProvider).deleteDraftDocument(docId);
      _syncAuthFromSnapshot(updated);
      state = state.copyWith(
        snapshot: updated,
        successMessage: 'Draft document removed.',
      );
      return true;
    } catch (e) {
      state = state.copyWith(errorMessage: ErrorMapper.toSafeUserMessage(e));
      return false;
    }
  }

  List<String> computeMissingRequirements() {
    return computeMissingKycRequirements(state);
  }

  Future<bool> submitFinalKyc() async {
    if (state.isSubmitting) return false;
    if (!state.form.termsAccepted) {
      state = state.copyWith(
        errorMessage:
            'Please confirm the verification declaration before submitting.',
      );
      return false;
    }
    final missing = computeMissingRequirements();
    if (missing.isNotEmpty) {
      state = state.copyWith(
        errorMessage:
            'Complete required KYC items before submitting: ${missing.take(2).join(', ')}${missing.length > 2 ? ' (+${missing.length - 2} more)' : ''}.',
      );
      return false;
    }

    state = state.copyWith(
      isSubmitting: true,
      clearError: true,
      clearSuccess: true,
    );
    try {
      final f = state.form;
      final payload = OnboardingUpsertPayload(
        mode: 'SUBMIT',
        personalInfo: PartnerPersonalInfo(
          fullName: f.fullName,
          dateOfBirth: f.dateOfBirth,
          gender: f.gender,
          residentialAddress: f.residentialAddress,
          state: f.state,
          district: f.district,
          city: f.city,
          pincode: f.pincode,
        ),
        aadhaarNumber:
            f.aadhaarNumber.trim().isNotEmpty ? f.aadhaarNumber : null,
        panNumber: f.panNumber.trim().isNotEmpty ? f.panNumber : null,
        licenceNumber:
            f.licenceNumber.trim().isNotEmpty ? f.licenceNumber : null,
        licenceHolderName: f.licenceHolderName,
        licenceIssueDate: f.licenceIssueDate,
        licenceExpiryDate: f.licenceExpiryDate,
        licenceCategory: f.licenceCategory,
        vehicleType: f.vehicleType.trim().isNotEmpty ? f.vehicleType : null,
        vehicleRegistrationNumber: f.vehicleRegistrationNumber.trim().isNotEmpty
            ? f.vehicleRegistrationNumber
            : null,
        vehicleMakeModel: f.vehicleMakeModel,
        vehicleOwnershipType: f.vehicleOwnershipType,
        bankAccountHolderName: f.bankAccountHolderName,
        bankName: f.bankName.trim().isNotEmpty ? f.bankName : null,
        bankAccountNumber:
            f.bankAccountNumber.trim().isNotEmpty ? f.bankAccountNumber : null,
        bankIfsc: f.bankIfsc.trim().isNotEmpty ? f.bankIfsc : null,
        bankAccountType: f.bankAccountType,
        termsAccepted: true,
      );

      final updated =
          await ref.read(kycRepositoryProvider).saveOrSubmitOnboarding(payload);
      _syncAuthFromSnapshot(updated);
      state = state.copyWith(
        isSubmitting: false,
        snapshot: updated,
        form: KycDraftFormValues.fromSnapshot(updated),
        successMessage: 'KYC submitted successfully for Admin verification.',
      );
      return true;
    } catch (e) {
      state = state.copyWith(
        isSubmitting: false,
        errorMessage: ErrorMapper.toSafeUserMessage(e),
      );
      return false;
    }
  }

  Future<Uint8List> loadDocumentPreviewBytes(String downloadPath) {
    return ref
        .read(kycRepositoryProvider)
        .fetchPrivateDocumentBytes(downloadPath);
  }

  void _syncAuthFromSnapshot(KycStatusSnapshot snap) {
    ref.read(authSessionProvider.notifier).syncKycOutcome(
          accountStatus: snap.accountStatus,
          kycStatus: snap.kycStatus,
          statusReason: snap.accountStatus == 'SUSPENDED'
              ? snap.suspensionReason
              : snap.rejectionReason,
        );
  }
}

final kycWorkflowControllerProvider =
    NotifierProvider<KycWorkflowController, KycWorkflowState>(
  KycWorkflowController.new,
);

List<String> computeMissingKycRequirements(KycWorkflowState state) {
  final missing = <String>[];
  final f = state.form;
  final snap = state.snapshot;
  final reqs = snap?.requirements ?? const KycRequirementsConfig();

  if (f.fullName.trim().length < 2) missing.add('Personal: Full Name');
  if (Validators.dateOfBirth18Plus(f.dateOfBirth) != null) {
    missing.add('Personal: Valid Date of Birth (18+)');
  }
  if (f.residentialAddress.trim().length < 5) {
    missing.add('Personal: Residential Address');
  }
  if (f.city.trim().isEmpty ||
      f.state.trim().isEmpty ||
      Validators.indianPincode(f.pincode) != null) {
    missing.add('Personal: City, State & 6-digit PIN');
  }

  final hasAadhaar = f.aadhaarNumber.trim().isNotEmpty ||
      (snap?.identityInfo.hasAadhaar == true);
  final hasPan =
      f.panNumber.trim().isNotEmpty || (snap?.identityInfo.hasPan == true);
  if ((reqs.aadhaarFrontRequired || reqs.aadhaarBackRequired) && !hasAadhaar) {
    missing.add('Identity: Aadhaar Number');
  }
  if (reqs.panRequired && !hasPan) missing.add('Identity: PAN Number');

  if (reqs.drivingLicenceRequired) {
    final hasDl = f.licenceNumber.trim().isNotEmpty ||
        (snap?.drivingLicence.hasLicenceNumber == true);
    if (!hasDl) missing.add('Driving Licence Number');
    if (f.licenceHolderName.trim().length < 2) {
      missing.add('Driving Licence: Holder Name');
    }
    if (f.licenceCategory.trim().isEmpty) {
      missing.add('Driving Licence: Category');
    }
    if (Validators.drivingLicenceExpiry(f.licenceExpiryDate,
            issueRaw: f.licenceIssueDate) !=
        null) {
      missing.add('Driving Licence: Unexpired Expiry Date');
    }
  }

  if (f.vehicleType.trim().isEmpty) missing.add('Vehicle Type');
  if (Validators.vehicleRegistration(f.vehicleRegistrationNumber) != null) {
    missing.add('Vehicle Registration Number');
  }

  if (reqs.drivingLicenceRequired &&
      f.vehicleType.trim().isNotEmpty &&
      f.licenceCategory.trim().isNotEmpty) {
    final matchedVehicle = reqs.vehicleCatalog
        .where((v) => v.code == f.vehicleType.trim())
        .toList();
    if (matchedVehicle.isNotEmpty) {
      final allowed = matchedVehicle.first.allowedLicenceCategories;
      if (allowed.isNotEmpty &&
          !allowed.contains(f.licenceCategory.trim().toUpperCase())) {
        missing.add(
          'Driving Licence Category (${f.licenceCategory}) incompatible with ${matchedVehicle.first.label}',
        );
      }
    }
  }

  if (reqs.bankDetailsRequired) {
    final hasAcc = f.bankAccountNumber.trim().isNotEmpty ||
        (snap?.bankDetails.hasAccountNumber == true);
    if (f.bankAccountHolderName.trim().length < 2) {
      missing.add('Bank Account Holder Name');
    }
    if (f.bankName.trim().isEmpty) missing.add('Bank Name');
    if (!hasAcc || Validators.ifscCode(f.bankIfsc) != null) {
      missing.add('Bank Account Number & Valid IFSC');
    }
  }

  for (final docType in reqs.mandatoryDocTypes) {
    final doc = snap?.documentForType(docType);
    if (doc == null) {
      missing.add('Upload: ${docType.replaceAll('_', ' ')}');
    } else if (doc.isRejected) {
      missing.add('Replace Rejected: ${doc.title}');
    }
  }

  if (snap != null) {
    for (final req in snap.additionalRequests) {
      if (req.isMandatory &&
          (req.status == 'NOT_UPLOADED' || req.status == 'REJECTED')) {
        missing.add('Additional Document: ${req.documentName}');
      }
    }
  }

  if (!f.termsAccepted) {
    missing.add('Accept Verification Declaration');
  }
  return missing;
}
