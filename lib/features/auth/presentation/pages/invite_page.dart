import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/di/locator.dart';
import '../../../../core/responsive/responsive_layout.dart';
import '../../data/auth_repository.dart';
import '../../logic/auth_cubit.dart';
import '../../logic/otp_cubit.dart';
import 'invite_page_mobile.dart';
import 'invite_page_web.dart';
import '../../../../l10n/l10n.dart';

/// Davet koduyla giris (kurumsal giris). Basari OTP sayfasiyla ayni: oturum
/// acilir, yonlendirme router'in auth dinleyicisinden gelir.
class InvitePage extends StatelessWidget {
  const InvitePage({super.key, this.email = ''});

  final String email;

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => OtpCubit(sl<AuthRepository>()),
      child: BlocListener<OtpCubit, OtpState>(
        listener: (context, state) {
          if (state.status == OtpStatus.success && state.user != null) {
            context.read<AuthCubit>().onAuthenticated(state.user!);
          } else if (state.status == OtpStatus.error) {
            ScaffoldMessenger.of(context)
              ..hideCurrentSnackBar()
              ..showSnackBar(SnackBar(
                  content:
                      Text(state.error ?? context.l10n.commonGenericError)));
          }
        },
        child: ResponsiveLayout(
          mobile: InviteMobilePage(email: email),
          web: InviteWebPage(email: email),
        ),
      ),
    );
  }
}
