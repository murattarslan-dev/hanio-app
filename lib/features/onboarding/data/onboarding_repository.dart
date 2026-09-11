import 'package:shared_preferences/shared_preferences.dart';

class OnboardingRepository {
  static const _hasSeenOnboardingKey = 'has_seen_onboarding';

  final SharedPreferences _prefs;

  OnboardingRepository(this._prefs);

  Future<bool> hasSeenOnboarding() async {
    return _prefs.getBool(_hasSeenOnboardingKey) ?? false;
  }

  Future<void> markOnboardingAsComplete() async {
    await _prefs.setBool(_hasSeenOnboardingKey, true);
  }

  Future<void> resetOnboarding() async {
    await _prefs.remove(_hasSeenOnboardingKey);
  }
}
