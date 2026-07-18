import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../widgets/otp_form.dart';

class OtpMobilePage extends StatelessWidget {
  const OtpMobilePage({super.key, required this.email});

  final String email;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Dogrulama'),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: () => context.go('/login'),
        ),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 440),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text('$email adresine gonderilen kodu gir',
                    style: Theme.of(context).textTheme.bodyMedium),
                const SizedBox(height: 24),
                OtpForm(email: email),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
