import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../logic/login_cubit.dart';

/// Paylasilan sirket kayit formu (web + mobil ayni formu kullanir).
class RegisterForm extends StatefulWidget {
  const RegisterForm({super.key});

  @override
  State<RegisterForm> createState() => _RegisterFormState();
}

class _RegisterFormState extends State<RegisterForm> {
  final _company = TextEditingController();
  final _owner = TextEditingController();
  final _email = TextEditingController();

  @override
  void dispose() {
    _company.dispose();
    _owner.dispose();
    _email.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<LoginCubit, LoginState>(
      builder: (context, state) {
        final loading = state.status == LoginStatus.loading;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: _company,
              decoration: const InputDecoration(
                labelText: 'Sirket adi',
                prefixIcon: Icon(Icons.business_outlined),
              ),
            ),
            const SizedBox(height: 16),
            TextField(
              controller: _owner,
              decoration: const InputDecoration(
                labelText: 'Ad Soyad (yetkili)',
                prefixIcon: Icon(Icons.person_outline),
              ),
            ),
            const SizedBox(height: 16),
            TextField(
              controller: _email,
              keyboardType: TextInputType.emailAddress,
              autocorrect: false,
              decoration: const InputDecoration(
                labelText: 'E-posta',
                prefixIcon: Icon(Icons.mail_outline),
              ),
            ),
            const SizedBox(height: 24),
            FilledButton(
              onPressed: loading
                  ? null
                  : () => context.read<LoginCubit>().register(
                        companyName: _company.text.trim(),
                        ownerName: _owner.text.trim(),
                        email: _email.text.trim(),
                      ),
              child: loading
                  ? const SizedBox(
                      height: 22, width: 22, child: CircularProgressIndicator(strokeWidth: 2))
                  : const Text('Kayit ol'),
            ),
            const SizedBox(height: 8),
            TextButton(
              onPressed: () => context.go('/login'),
              child: const Text('Zaten hesabin var mi? Giris yap'),
            ),
          ],
        );
      },
    );
  }
}
