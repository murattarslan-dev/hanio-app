import 'package:get_it/get_it.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../network/dio_client.dart';
import '../push/push_service.dart';
import '../storage/token_storage.dart';
import '../../features/auth/data/auth_repository.dart';
import '../../features/onboarding/data/onboarding_repository.dart';

final sl = GetIt.instance;

Future<void> setupLocator(Map<String, String> deviceHeaders) async {
  final tokenStorage = TokenStorage();
  sl.registerSingleton<TokenStorage>(tokenStorage);

  final client = DioClient(tokenStorage, deviceHeaders);
  sl.registerSingleton<DioClient>(client);

  sl.registerSingleton<AuthRepository>(AuthRepository(client, tokenStorage));
  sl.registerSingleton<PushService>(PushService(client));

  final prefs = await SharedPreferences.getInstance();
  sl.registerSingleton<OnboardingRepository>(OnboardingRepository(prefs));
}
