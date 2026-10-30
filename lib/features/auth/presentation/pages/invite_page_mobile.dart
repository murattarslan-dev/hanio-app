import 'package:flutter/material.dart';

import '../../../../core/widgets/hanio_logo.dart';
import '../widgets/invite_form.dart';

class InviteMobilePage extends StatelessWidget {
  const InviteMobilePage({super.key, required this.email});

  final String email;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 440),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Center(child: HanioLogo(size: 72)),
                  const SizedBox(height: 16),
                  Text('Davet koduyla giriş',
                      textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.headlineSmall),
                  const SizedBox(height: 4),
                  Text('Ekibine katılmak için davet e-postasındaki kodu gir',
                      textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                          color: Theme.of(context).colorScheme.outline)),
                  const SizedBox(height: 32),
                  InviteForm(email: email),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
