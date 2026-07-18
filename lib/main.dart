import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import 'core/config/env.dart';
import 'core/device/device_info.dart';
import 'core/di/locator.dart';
import 'core/network/dio_client.dart';
import 'core/router/app_router.dart';
import 'core/theme/app_theme.dart';
import 'features/auth/data/auth_repository.dart';
import 'features/auth/logic/auth_cubit.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  debugPrint('[mio] API base: ${Env.baseUrl}');
  final deviceHeaders = await collectDeviceHeaders();
  await setupLocator(deviceHeaders);

  final authCubit = AuthCubit(sl<AuthRepository>());
  // Refresh basarisiz olunca oturumu kapat.
  sl<DioClient>().onSessionExpired = authCubit.sessionExpired;

  runApp(MioApp(authCubit: authCubit));
}

class MioApp extends StatelessWidget {
  MioApp({super.key, required AuthCubit authCubit})
      : authCubit = authCubit,
        _router = createRouter(authCubit);

  final AuthCubit authCubit;
  final GoRouter _router;

  @override
  Widget build(BuildContext context) {
    return BlocProvider.value(
      value: authCubit,
      child: MaterialApp.router(
        title: 'Mio',
        debugShowCheckedModeBanner: false,
        theme: AppTheme.light(),
        darkTheme: AppTheme.dark(),
        themeMode: ThemeMode.system,
        routerConfig: _router,
      ),
    );
  }
}
