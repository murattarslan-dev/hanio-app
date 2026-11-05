import 'package:flutter/material.dart';

import '../widgets/auth_web_layout.dart';
import '../widgets/register_form.dart';

class RegisterWebPage extends StatelessWidget {
  const RegisterWebPage({super.key});

  @override
  Widget build(BuildContext context) {
    return AuthWebLayout(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('Şirket hesabı oluştur',
              style: Theme.of(context).textTheme.headlineSmall),
          const SizedBox(height: 8),
          Text('Firma bilgilerini gir, e-postana gelen kodla doğrula.',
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
