import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';

import '../../auth_module.dart';
import '../widgets/register_form.dart';
import '../../../../l10n/l10n.dart';

class RegisterMobilePage extends StatelessWidget {
  const RegisterMobilePage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(context.l10n.authRegisterButton),
        leading: IconButton(
          tooltip: context.l10n.authBack,
          icon: const Icon(Icons.arrow_back),
          // Login'e push ile gelindi; pop ile geri don.
          onPressed: () => context.canPop() ? context.pop() : context.goLogin(),
        ),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 440),
            child: const Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [RegisterForm()],
            ),
          ),
        ),
      ),
    );
  }
}
