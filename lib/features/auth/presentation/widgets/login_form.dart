import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/legal_links.dart';
import '../../auth_module.dart';
import '../../logic/login_cubit.dart';

/// Paylasilan giris formu (email + Kod Gonder + kayit linki).
/// Hem web hem mobil sayfa tasarimi bu widget'i kullanir.
class LoginForm extends StatefulWidget {
  const LoginForm({super.key});

  @override
  State<LoginForm> createState() => _LoginFormState();
}

class _LoginFormState extends State<LoginForm> {
  final _email = TextEditingController();

  @override
  void dispose() {
    _email.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return BlocBuilder<LoginCubit, LoginState>(
      builder: (context, state) {
        final loading = state.status == LoginStatus.loading;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            // E-posta etiketi + alani (tasarim: label ustte, surface-2 dolgu)
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Text(
                'E-posta',
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                  color: p.ink2,
                ),
              ),
            ),
            TextField(
              controller: _email,
              keyboardType: TextInputType.emailAddress,
              autocorrect: false,
              style: TextStyle(fontSize: 14.5, color: p.onSurface),
              decoration: InputDecoration(
                hintText: 'ad@firma.com',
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
              ),
            ),
            const SizedBox(height: 14),
            // Birincil buton: "Giris kodu gonder" (teal, beyaz metin)
            SizedBox(
              height: 50,
              child: FilledButton(
                style: FilledButton.styleFrom(
                  backgroundColor: p.primary,
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                  textStyle: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                onPressed: loading
                    ? null
                    : () => context
                        .read<LoginCubit>()
                        .requestOtp(_email.text.trim()),
                child: loading
                    ? const SizedBox(
                        height: 22,
                        width: 22,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : const Text('Giris kodu gonder'),
              ),
            ),
            const SizedBox(height: 12),
            // Guvenlik notu: sifre yok, kod ile giris
            Row(
              children: [
                Icon(Icons.verified_user_outlined, size: 15, color: p.ink3),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Sifre yok — guvenli kod ile giris.',
                    style: TextStyle(fontSize: 12.5, color: p.ink3),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            // Kurumsal giris: ekip arkadasinin davetiyle gelen kod ile giris.
            // Normal akis (Kod gonder) yeni kod uretip davetteki kodu gecersiz
            // kilacagi icin davetliler ayri ekrana yonlendirilir.
            SizedBox(
              height: 46,
              child: OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  foregroundColor: p.primary,
                  side: BorderSide(color: p.line2),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                  textStyle: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                onPressed: loading
                    ? null
                    : () => context.goInvite(
                        email: _email.text.trim(), from: context.resumeFrom),
                icon: const Icon(Icons.mark_email_read_outlined, size: 18),
                label: const Text('Davet kodum var (kurumsal giriş)'),
              ),
            ),
            const SizedBox(height: 18),
            // Kayit linki (nav: pushRegister korunur)
            Align(
              alignment: Alignment.centerLeft,
              child: Wrap(
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Text(
                    'Hesabin yok mu? ',
                    style: TextStyle(fontSize: 13.5, color: p.ink3),
                  ),
                  GestureDetector(
                    // Register'i login'in ustune push ediyoruz (auth modul nav API'si).
                    onTap: () => context.pushRegister(from: context.resumeFrom),
                    child: Text(
                      'Kayit ol',
                      style: TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w800,
                        color: p.primary,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            // Yasal: gizlilik + sozlesme (login'in ustune push, geri butonu kabuktan)
            Wrap(
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Text('Devam ederek ',
                    style: TextStyle(fontSize: 12, height: 1.5, color: p.ink3)),
                GestureDetector(
                  onTap: () => openLegal(kPrivacyUrl),
                  child: Text('Gizlilik Politikası',
                      style: TextStyle(
                          fontSize: 12,
                          height: 1.5,
                          fontWeight: FontWeight.w700,
                          color: p.primary)),
                ),
                Text(' ve ',
                    style: TextStyle(fontSize: 12, height: 1.5, color: p.ink3)),
                GestureDetector(
                  onTap: () => openLegal(kTermsUrl),
                  child: Text('Kullanıcı Sözleşmesi',
                      style: TextStyle(
                          fontSize: 12,
                          height: 1.5,
                          fontWeight: FontWeight.w700,
                          color: p.primary)),
                ),
                Text("'ni kabul etmiş olursunuz.",
                    style: TextStyle(fontSize: 12, height: 1.5, color: p.ink3)),
              ],
            ),
          ],
        );
      },
    );
  }
}
