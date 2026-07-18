import 'package:get_it/get_it.dart';

import '../network/dio_client.dart';
import '../storage/token_storage.dart';
import '../../features/auth/data/auth_repository.dart';

final sl = GetIt.instance;

Future<void> setupLocator() async {
  final tokenStorage = TokenStorage();
  sl.registerSingleton<TokenStorage>(tokenStorage);

  final client = DioClient(tokenStorage);
  sl.registerSingleton<DioClient>(client);

  sl.registerSingleton<AuthRepository>(AuthRepository(client, tokenStorage));
}
