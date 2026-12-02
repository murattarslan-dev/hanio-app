import 'package:material_ui/material_ui.dart';

import '../widgets/auth_web_layout.dart';
import '../widgets/register_form.dart';
import '../../../../l10n/l10n.dart';

class RegisterWebPage extends StatelessWidget {
  const RegisterWebPage({super.key});

  @override
  Widget build(BuildContext context) {
    return AuthWebLayout(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(context.l10n.authRegisterTitle,
              style: Theme.of(context).textTheme.headlineSmall),
          const SizedBox(height: 8),
          Text(context.l10n.authRegisterSubtitle,
              style: Theme.of(context)
                  .textTheme
                  .bodyMedium
                  ?.copyWith(color: Theme.of(context).colorScheme.outline)),
          const SizedBox(height: 28),
          const RegisterForm(showTitle: false),
        ],
      ),
    );
  }
}
