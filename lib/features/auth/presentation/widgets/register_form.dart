import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/legal_links.dart';
import '../../auth_module.dart';
import '../../logic/login_cubit.dart';

/// Paylasilan sirket kayit formu (web + mobil ayni formu kullanir).
class RegisterForm extends StatefulWidget {
  const RegisterForm({super.key});

  @override
  State<RegisterForm> createState() => _RegisterFormState();
}

class _RegisterFormState extends State<RegisterForm> {
  final _company = TextEditingController();
  final _first = TextEditingController();
  final _last = TextEditingController();
  final _email = TextEditingController();

  @override
  void dispose() {
    _company.dispose();
    _first.dispose();
    _last.dispose();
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
            Text(
              'Hesap olustur',
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.w800,
                color: p.onSurface,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              'Firma bilgilerini gir, e-posta kodunla dogrula.',
              style: TextStyle(fontSize: 13.5, color: p.ink3),
            ),
            const SizedBox(height: 16),
            _field(
              p: p,
              label: 'Firma adi',
              controller: _company,
              hint: 'Orn. Yilmaz Gida Ltd. Sti.',
            ),
            const SizedBox(height: 13),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: _field(
                    p: p,
                    label: 'Isim',
                    controller: _first,
                    hint: 'Elif',
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _field(
                    p: p,
                    label: 'Soyisim',
                    controller: _last,
                    hint: 'Demir',
                  ),
                ),
              ],
            ),
            const SizedBox(height: 13),
            _field(
              p: p,
              label: 'E-posta',
              controller: _email,
              hint: 'ad@firma.com',
              keyboardType: TextInputType.emailAddress,
            ),
            const SizedBox(height: 14),
            _KvkkNotice(palette: p),
            const SizedBox(height: 16),
            Material(
              color: Colors.transparent,
              child: InkWell(
                borderRadius: BorderRadius.circular(12),
                onTap: loading
                    ? null
                    : () => context.read<LoginCubit>().register(
                          companyName: _company.text.trim(),
                          ownerName:
                              '${_first.text.trim()} ${_last.text.trim()}'
                                  .trim(),
                          email: _email.text.trim(),
                        ),
                child: Container(
                  height: 50,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: p.primary,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: loading
                      ? const SizedBox(
                          height: 22,
                          width: 22,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            valueColor:
                                AlwaysStoppedAnimation<Color>(Colors.white),
                          ),
                        )
                      : const Text(
                          'Kayit ol',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 15,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                ),
              ),
            ),
            const SizedBox(height: 16),
            Center(
              child: GestureDetector(
                // Login'den push ile gelindi; pop ile geri don (yeni login acma).
                onTap: () =>
                    context.canPop() ? context.pop() : context.goLogin(),
                child: RichText(
                  text: TextSpan(
                    text: 'Zaten hesabin var mi? ',
                    style: TextStyle(fontSize: 13.5, color: p.ink3),
                    children: [
                      TextSpan(
                        text: 'Giris yap',
                        style: TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w800,
                          color: p.onSurface,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _field({
    required AppPalette p,
    required String label,
    required TextEditingController controller,
    String? hint,
    TextInputType? keyboardType,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: TextStyle(
            fontSize: 12.5,
            fontWeight: FontWeight.w700,
            color: p.ink2,
          ),
        ),
        const SizedBox(height: 6),
        TextField(
          controller: controller,
          keyboardType: keyboardType,
          autocorrect: false,
          style: TextStyle(fontSize: 14.5, color: p.onSurface),
          decoration: InputDecoration(
            isDense: true,
            hintText: hint,
            hintStyle: TextStyle(fontSize: 14.5, color: p.ink3),
            filled: true,
            fillColor: p.surfaceAlt,
            contentPadding:
                const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(11),
              borderSide: BorderSide(color: p.line2),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(11),
              borderSide: BorderSide(color: p.line2),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(11),
              borderSide: BorderSide(color: p.primary),
            ),
          ),
        ),
      ],
    );
  }
}

/// KVKK / gizlilik bilgilendirmesi. Metindeki baglantilarin state/cubit'te
/// gidecegi bir hedef olmadigindan yalnizca gorsel olarak vurgulanir.
class _KvkkNotice extends StatelessWidget {
  const _KvkkNotice({required this.palette});

  final AppPalette palette;

  @override
  Widget build(BuildContext context) {
    final p = palette;
    final base = TextStyle(fontSize: 12.5, height: 1.6, color: p.ink3);
    final link = TextStyle(
      fontSize: 12.5,
      height: 1.6,
      fontWeight: FontWeight.w700,
      color: p.primary,
    );
    return Wrap(
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        Text('Üye olduğunuzda ', style: base),
        GestureDetector(
          onTap: () => openLegal(kPrivacyUrl),
          child: Text('Gizlilik Politikası', style: link),
        ),
        Text(' ve ', style: base),
        GestureDetector(
          onTap: () => openLegal(kTermsUrl),
          child: Text('Kullanıcı Sözleşmesi', style: link),
        ),
        Text("'ni kabul etmiş sayılırsınız.", style: base),
      ],
    );
  }
}
