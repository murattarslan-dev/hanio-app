import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:equatable/equatable.dart';
import '../../../l10n/l10n.dart';
import '../data/onboarding_repository.dart';

part 'onboarding_state.dart';

class OnboardingCubit extends Cubit<OnboardingState> {
  final OnboardingRepository _repository;

  OnboardingCubit(this._repository) : super(const OnboardingInitial());

  Future<void> check() async {
    emit(const OnboardingLoading());
    try {
      final hasSeen = await _repository.hasSeenOnboarding();
      if (hasSeen) {
        emit(const OnboardingCompleted());
      } else {
        emit(const OnboardingNotSeen());
      }
    } catch (e) {
      emit(OnboardingError(l10nCurrent.onboardingLoadError));
    }
  }

  Future<void> markAsComplete() async {
    try {
      await _repository.markOnboardingAsComplete();
      emit(const OnboardingCompleted());
    } catch (e) {
      emit(OnboardingError(l10nCurrent.onboardingSaveError));
    }
  }
}
