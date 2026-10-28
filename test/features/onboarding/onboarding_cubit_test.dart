import 'package:flutter_test/flutter_test.dart';
import 'package:hanio_app/features/onboarding/data/onboarding_repository.dart';
import 'package:hanio_app/features/onboarding/logic/onboarding_cubit.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  group('OnboardingCubit', () {
    late OnboardingCubit onboardingCubit;
    late OnboardingRepository onboardingRepository;

    setUp(() async {
      // Use SharedPreferences in memory for testing
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      onboardingRepository = OnboardingRepository(prefs);
      onboardingCubit = OnboardingCubit(onboardingRepository);
    });

    test('initial state is OnboardingInitial', () {
      expect(onboardingCubit.state, isA<OnboardingInitial>());
    });

    group('check()', () {
      test('emits OnboardingNotSeen when flag is not set', () async {
        expect(
          onboardingCubit.stream,
          emitsInOrder([
            isA<OnboardingLoading>(),
            isA<OnboardingNotSeen>(),
          ]),
        );

        await onboardingCubit.check();
      });

      test('emits OnboardingCompleted when flag is true', () async {
        await onboardingRepository.markOnboardingAsComplete();

        expect(
          onboardingCubit.stream,
          emitsInOrder([
            isA<OnboardingLoading>(),
            isA<OnboardingCompleted>(),
          ]),
        );

        await onboardingCubit.check();
      });
    });

    group('markAsComplete()', () {
      test('sets flag and emits OnboardingCompleted', () async {
        expect(
          onboardingCubit.stream,
          emitsInOrder([
            isA<OnboardingCompleted>(),
          ]),
        );

        await onboardingCubit.markAsComplete();

        // Verify flag was set
        final hasSeenOnboarding =
            await onboardingRepository.hasSeenOnboarding();
        expect(hasSeenOnboarding, true);
      });
    });

    group('state flow', () {
      test('check() then mark complete flow', () async {
        // Initial check - not seen
        expect(
          onboardingCubit.stream,
          emitsInOrder([
            isA<OnboardingLoading>(),
            isA<OnboardingNotSeen>(),
            isA<OnboardingCompleted>(),
          ]),
        );

        await onboardingCubit.check();
        await onboardingCubit.markAsComplete();
      });
    });
  });
}
