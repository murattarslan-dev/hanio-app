import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/widgets/hanio_logo.dart';
import '../../../../core/widgets/hanio_ui.dart';
import '../../../onboarding/logic/onboarding_cubit.dart';
import '../../logic/auth_cubit.dart';

class SplashPage extends StatefulWidget {
  const SplashPage({super.key});

  @override
  State<SplashPage> createState() => _SplashPageState();
}

class _SplashPageState extends State<SplashPage> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      // Check both onboarding and auth status; router redirect will handle navigation
      context.read<OnboardingCubit>().check();
      context.read<AuthCubit>().check();
    });
  }

  @override
  Widget build(BuildContext context) {
    // Oturum kontrolu ag hatasiyla biterse spinner yerine hata + "Tekrar dene"
    // (gecerli oturum girise atilmaz).
    final error = context.select((AuthCubit c) => c.state.error);
    return Scaffold(
      body: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const HanioLogo(size: 88),
            const SizedBox(height: 28),
            if (error == null)
              const SizedBox(
                height: 22,
                width: 22,
                child: CircularProgressIndicator(strokeWidth: 2),
              )
            else
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 24),
                child: HanioError(
                    message: error,
                    onRetry: () => context.read<AuthCubit>().check()),
              ),
          ],
        ),
      ),
    );
  }
}
