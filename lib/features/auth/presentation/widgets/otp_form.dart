import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/di/locator.dart';
import '../../data/auth_repository.dart';
import '../../logic/otp_cubit.dart';

/// Paylasilan OTP dogrulama formu (web + mobil ayni formu kullanir).
class OtpForm extends StatefulWidget {
  const OtpForm({super.key, required this.email});

  final String email;

  @override
  State<OtpForm> createState() => _OtpFormState();
}

class _OtpFormState extends State<OtpForm> {
  final _code = TextEditingController();

  @override
  void dispose() {
    _code.dispose();
    super.dispose();
  }

  Future<void> _resend() async {
    try {
      await sl<AuthRepository>().requestOtp(widget.email);
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('Kod tekrar gonderildi')));
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<OtpCubit, OtpState>(
      builder: (context, state) {
        final loading = state.status == OtpStatus.loading;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: _code,
              keyboardType: TextInputType.number,
              maxLength: 6,
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 24, letterSpacing: 8),
              decoration: const InputDecoration(counterText: '', hintText: '------'),
            ),
            const SizedBox(height: 16),
            FilledButton(
              onPressed: loading
                  ? null
                  : () => context
                      .read<OtpCubit>()
                      .verify(email: widget.email, code: _code.text.trim()),
              child: loading
                  ? const SizedBox(
                      height: 22, width: 22, child: CircularProgressIndicator(strokeWidth: 2))
                  : const Text('Dogrula'),
            ),
            const SizedBox(height: 8),
            TextButton(onPressed: _resend, child: const Text('Kodu tekrar gonder')),
          ],
        );
      },
    );
  }
}
