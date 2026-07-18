import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/di/locator.dart';
import '../../../../core/responsive/responsive_layout.dart';
import '../../data/auth_repository.dart';
import '../../logic/login_cubit.dart';
import 'register_page_mobile.dart';
import 'register_page_web.dart';

class RegisterPage extends StatelessWidget {
  const RegisterPage({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => LoginCubit(sl<AuthRepository>()),
      child: BlocListener<LoginCubit, LoginState>(
        listener: (context, state) {
          if (state.status == LoginStatus.otpSent) {
            context.go('/otp', extra: state.email);
          } else if (state.status == LoginStatus.error) {
            ScaffoldMessenger.of(context)
              ..hideCurrentSnackBar()
              ..showSnackBar(SnackBar(content: Text(state.error ?? 'Hata')));
          }
        },
        child: const ResponsiveLayout(
          mobile: RegisterMobilePage(),
          web: RegisterWebPage(),
        ),
      ),
    );
  }
}
