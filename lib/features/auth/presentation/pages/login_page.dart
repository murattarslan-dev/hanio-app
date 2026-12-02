import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../../core/di/locator.dart';
import '../../auth_module.dart';
import '../../../../core/responsive/responsive_layout.dart';
import '../../data/auth_repository.dart';
import '../../logic/login_cubit.dart';
import 'login_page_mobile.dart';
import 'login_page_web.dart';
import '../../../../l10n/l10n.dart';

/// Cubit + navigasyon/hata dinleyicisi burada (paylasilan);
/// tasarim web/mobil olarak ayrisir.
class LoginPage extends StatelessWidget {
  const LoginPage({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => LoginCubit(sl<AuthRepository>()),
      child: BlocListener<LoginCubit, LoginState>(
        listener: (context, state) {
          if (state.status == LoginStatus.otpSent) {
            context.goOtp(state.email, from: context.resumeFrom);
          } else if (state.status == LoginStatus.error) {
            ScaffoldMessenger.of(context)
              ..hideCurrentSnackBar()
              ..showSnackBar(SnackBar(
                  content:
                      Text(state.error ?? context.l10n.commonGenericError)));
          }
        },
        child: const ResponsiveLayout(
          mobile: LoginMobilePage(),
          web: LoginWebPage(),
        ),
      ),
    );
  }
}
