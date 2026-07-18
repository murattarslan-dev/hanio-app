import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../widgets/register_form.dart';

class RegisterMobilePage extends StatelessWidget {
  const RegisterMobilePage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Sirket olustur'),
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
