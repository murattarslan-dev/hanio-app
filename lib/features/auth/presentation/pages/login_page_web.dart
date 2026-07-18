import 'package:flutter/material.dart';

import '../widgets/auth_web_layout.dart';
import '../widgets/login_form.dart';

class LoginWebPage extends StatelessWidget {
  const LoginWebPage({super.key});

  @override
  Widget build(BuildContext context) {
    return AuthWebLayout(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('Giris yap', style: Theme.of(context).textTheme.headlineSmall),
          const SizedBox(height: 8),
          Text('Devam etmek icin e-postani gir',
              style: Theme.of(context)
                  .textTheme
                  .bodyMedium
                  ?.copyWith(color: Theme.of(context).colorScheme.outline)),
          const SizedBox(height: 28),
          const LoginForm(),
        ],
      ),
    );
  }
}
