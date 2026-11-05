import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/di/locator.dart';
import '../../../../core/theme/app_theme.dart';
import '../../auth_module.dart';
import '../../data/auth_repository.dart';
import '../../logic/invite_input.dart';
import '../../logic/otp_cubit.dart';

/// Davet koduyla giris formu: e-posta + davetteki kod tek ekranda. Kod
/// dogrulaninca API kullaniciyi davet eden sirkette yaratir ve oturum acar.
/// Web ve mobil sayfa ayni formu kullanir.
class InviteForm extends StatefulWidget {
  const InviteForm({super.key, this.email = ''});

  /// Davet mailindeki linkten gelen e-posta (bos olabilir).
  final String email;

  @override
  State<InviteForm> createState() => _InviteFormState();
}

class _InviteFormState extends State<InviteForm> {
  late final _email = TextEditingController(text: widget.email);
  final _code = TextEditingController();
  bool _resending = false;

  @override
  void dispose() {
    _email.dispose();
    _code.dispose();
    super.dispose();
  }

  void _snack(String msg) => ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(msg)));

  void _submit() {
    final err = inviteInputError(_email.text, _code.text);
    if (err != null) return _snack(err);
    FocusScope.of(context).unfocus();
    context.read<OtpCubit>().verify(
        email: normalizeInviteEmail(_email.text),
        code: normalizeInviteCode(_code.text));
  }

  /// Davet kodu kisa surelidir; davet hala gecerliyse API ayni davet icin
  /// yeni kod gonderir (request-otp). Yanit her durumda aynidir.
  Future<void> _resend() async {
    final email = normalizeInviteEmail(_email.text);
    final err = inviteInputError(email, '0000');
    if (err != null) return _snack(err);
    setState(() => _resending = true);
    try {
      await sl<AuthRepository>().requestOtp(email);
      _code.clear();
      if (mounted) {
        _snack('Davet geçerliyse yeni kod $email adresine gönderildi.');
      }
    } catch (e) {
      if (mounted) _snack(sl<AuthRepository>().errorMessage(e));
    } finally {
      if (mounted) setState(() => _resending = false);
    }
  }

  InputDecoration _decoration(AppPalette p, String hint) => InputDecoration(
        hintText: hint,
        hintStyle: TextStyle(fontSize: 14.5, color: p.ink3),
        filled: true,
        fillColor: p.surfaceAlt,
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(11),
          borderSide: BorderSide(color: p.line2),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(11),
          borderSide: BorderSide(color: p.primary, width: 1.5),
        ),
      );

  Widget _label(AppPalette p, String text) => Padding(
        padding: const EdgeInsets.only(bottom: 6),
        child: Text(text,
            style: TextStyle(
                fontSize: 12.5, fontWeight: FontWeight.w700, color: p.ink2)),
      );

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return BlocBuilder<OtpCubit, OtpState>(
      builder: (context, state) {
        final loading = state.status == OtpStatus.loading;
        return AutofillGroup(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              _label(p, 'Davet edilen e-posta'),
              TextField(
                controller: _email,
                keyboardType: TextInputType.emailAddress,
                autocorrect: false,
                autofillHints: const [AutofillHints.email],
                textInputAction: TextInputAction.next,
                style: TextStyle(fontSize: 14.5, color: p.onSurface),
                decoration: _decoration(p, 'ad@firma.com'),
              ),
              const SizedBox(height: 14),
              _label(p, 'Davet kodu'),
              TextField(
                controller: _code,
                keyboardType: TextInputType.number,
                autofillHints: const [AutofillHints.oneTimeCode],
                inputFormatters: [
                  FilteringTextInputFormatter.allow(RegExp(r'[0-9 -]')),
                  LengthLimitingTextInputFormatter(12),
                ],
                textInputAction: TextInputAction.done,
                onSubmitted: (_) => loading ? null : _submit(),
                style: TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 6,
                    color: p.onSurface),
                decoration: _decoration(p, '••••••'),
              ),
              const SizedBox(height: 16),
              SizedBox(
                height: 50,
                child: FilledButton(
                  style: FilledButton.styleFrom(
                    backgroundColor: p.primary,
                    foregroundColor: p.onPrimary,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                    textStyle: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  onPressed: loading ? null : _submit,
                  child: loading
                      ? SizedBox(
                          height: 22,
                          width: 22,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: p.onPrimary,
                          ),
                        )
                      : const Text('Ekibe katıl'),
                ),
              ),
              const SizedBox(height: 8),
              Center(
                child: TextButton(
                  onPressed: _resending || loading ? null : _resend,
                  child: _resending
                      ? const SizedBox(
                          height: 18,
                          width: 18,
                          child: CircularProgressIndicator(strokeWidth: 2))
                      : Text(
                          'Kodun süresi mi doldu? Yeni kod gönder',
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                            color: p.ink3,
                          ),
                        ),
                ),
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Icon(Icons.groups_2_outlined, size: 15, color: p.ink3),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Kod, ekip arkadaşının gönderdiği davet e-postasındadır. '
                      'Giriş yapınca davet eden şirketin hesabına katılırsın.',
                      style:
                          TextStyle(fontSize: 12.5, height: 1.4, color: p.ink3),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 18),
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton(
                  onPressed: () => context.goLogin(),
                  child: Text(
                    'Normal girişe dön',
                    style: TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w800,
                      color: p.primary,
                    ),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}
