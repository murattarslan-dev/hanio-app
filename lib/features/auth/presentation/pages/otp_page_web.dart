import 'package:flutter/material.dart';

import '../widgets/auth_web_layout.dart';
import '../widgets/otp_form.dart';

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
          Text('Dogrulama', style: Theme.of(context).textTheme.headlineSmall),
          const SizedBox(height: 8),
          Text('$email adresine gonderilen kodu gir',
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
