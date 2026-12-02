import 'package:material_ui/material_ui.dart';

import '../widgets/auth_web_layout.dart';
import '../widgets/otp_form.dart';
import '../../../../l10n/l10n.dart';

class OtpWebPage extends StatelessWidget {
  const OtpWebPage({super.key, required this.email});

  final String email;

  @override
  Widget build(BuildContext context) {
    return AuthWebLayout(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(context.l10n.authOtpTitle,
              style: Theme.of(context).textTheme.headlineSmall),
          const SizedBox(height: 8),
          Text(context.l10n.authOtpSubtitle(email),
              style: Theme.of(context)
                  .textTheme
                  .bodyMedium
                  ?.copyWith(color: Theme.of(context).colorScheme.outline)),
          const SizedBox(height: 28),
          OtpForm(email: email),
        ],
      ),
    );
  }
}
