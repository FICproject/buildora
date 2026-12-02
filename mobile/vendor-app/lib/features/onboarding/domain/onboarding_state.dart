import 'package:equatable/equatable.dart';

/// Persistent first-time onboarding status separated strictly from authentication state.
class OnboardingState extends Equatable {
  const OnboardingState({
    required this.isCompleted,
    this.isLoaded = false,
    this.isSaving = false,
    this.errorMessage,
  });

  const OnboardingState.initial()
      : isCompleted = false,
        isLoaded = false,
        isSaving = false,
        errorMessage = null;

  final bool isCompleted;
  final bool isLoaded;
  final bool isSaving;
  final String? errorMessage;

  OnboardingState copyWith({
    bool? isCompleted,
    bool? isLoaded,
    bool? isSaving,
    String? errorMessage,
    bool clearError = false,
  }) {
    return OnboardingState(
      isCompleted: isCompleted ?? this.isCompleted,
      isLoaded: isLoaded ?? this.isLoaded,
      isSaving: isSaving ?? this.isSaving,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
    );
  }

  @override
  List<Object?> get props => <Object?>[
        isCompleted,
        isLoaded,
        isSaving,
        errorMessage,
      ];
}
