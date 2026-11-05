import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../auth_module.dart';
import '../widgets/register_form.dart';

class RegisterMobilePage extends StatelessWidget {
  const RegisterMobilePage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Kayıt ol'),
        leading: IconButton(
          tooltip: 'Geri',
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
