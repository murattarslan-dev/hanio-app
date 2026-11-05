import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:equatable/equatable.dart';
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
      emit(const OnboardingError('Tanıtım durumu okunamadı.'));
    }
  }

  Future<void> markAsComplete() async {
    try {
      await _repository.markOnboardingAsComplete();
      emit(const OnboardingCompleted());
    } catch (e) {
      emit(const OnboardingError(
          'Tanıtımın tamamlandığı kaydedilemedi; uygulama bir sonraki açılışta tanıtımı yeniden gösterebilir.'));
    }
  }
}
