import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/form_values.dart';
import '../../../../core/utils/legal_links.dart';
import '../../auth_module.dart';
import '../../logic/login_cubit.dart';
import '../../../../l10n/l10n.dart';

/// Paylasilan sirket kayit formu (web + mobil ayni formu kullanir).
class RegisterForm extends StatefulWidget {
  const RegisterForm({super.key, this.showTitle = true});

  /// Web sayfasi basligi kendisi yazar; orada form basligi gizlenir.
  final bool showTitle;

  @override
  State<RegisterForm> createState() => _RegisterFormState();
}

class _RegisterFormState extends State<RegisterForm> {
  final _company = TextEditingController();
  final _first = TextEditingController();
  final _last = TextEditingController();
  final _email = TextEditingController();
  final _formKey = GlobalKey<FormState>();

  void _submit() {
    final cubit = context.read<LoginCubit>();
    if (cubit.state.status == LoginStatus.loading) return;
    if (!(_formKey.currentState?.validate() ?? false)) return;
    TextInput.finishAutofillContext();
    cubit.register(
      companyName: _company.text.trim(),
      ownerName: '${_first.text.trim()} ${_last.text.trim()}'.trim(),
      email: _email.text.trim(),
    );
  }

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
        return AutofillGroup(
            child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              if (widget.showTitle) ...[
                Text(
                  context.l10n.authRegisterTitle,
                  style: context.type.kpi,
                ),
                const SizedBox(height: 4),
                Text(
                  context.l10n.authRegisterSubtitle,
                  style: context.type.bodySm.copyWith(color: p.ink3),
                ),
                const SizedBox(height: 16),
              ],
              _field(
                p: p,
                label: context.l10n.authRegisterCompanyLabel,
                controller: _company,
                hint: context.l10n.authRegisterCompanyHint,
                autofill: AutofillHints.organizationName,
                capitalization: TextCapitalization.words,
                validator: (v) => requiredText(v,
                    message: context.l10n.authRegisterCompanyRequired),
              ),
              const SizedBox(height: 13),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: _field(
                      p: p,
                      label: context.l10n.authRegisterFirstNameLabel,
                      controller: _first,
                      hint: context.l10n.authRegisterFirstNameHint,
                      autofill: AutofillHints.givenName,
                      capitalization: TextCapitalization.words,
                      validator: (v) => requiredText(v,
                          message: context.l10n.authRegisterFirstNameRequired),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _field(
                      p: p,
                      label: context.l10n.authRegisterLastNameLabel,
                      controller: _last,
                      hint: context.l10n.authRegisterLastNameHint,
                      autofill: AutofillHints.familyName,
                      capitalization: TextCapitalization.words,
                      validator: (v) => requiredText(v,
                          message: context.l10n.authRegisterLastNameRequired),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 13),
              _field(
                p: p,
                label: context.l10n.authEmailLabel,
                controller: _email,
                hint: context.l10n.authEmailHint,
                keyboardType: TextInputType.emailAddress,
                autofill: AutofillHints.email,
                validator: (v) => emailText(v, required: true),
                last: true,
              ),
              const SizedBox(height: 14),
              _KvkkNotice(palette: p),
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
                    textStyle: context.type.title,
                  ),
                  onPressed: loading ? null : _submit,
                  child: loading
                      ? SizedBox(
                          height: 22,
                          width: 22,
                          child: CircularProgressIndicator(
                              strokeWidth: 2, color: p.onPrimary),
                        )
                      : Text(context.l10n.authRegisterButton),
                ),
              ),
              const SizedBox(height: 16),
              Center(
                child: InkWell(
                  borderRadius: BorderRadius.circular(8),
                  // Login'den push ile gelindi; pop ile geri don (yeni login acma).
                  onTap: () =>
                      context.canPop() ? context.pop() : context.goLogin(),
                  child: Padding(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 8, vertical: 12),
                    child: RichText(
                      text: TextSpan(
                        text: context.l10n.authRegisterHaveAccount,
                        style: context.type.bodySm.copyWith(color: p.ink3),
                        children: [
                          TextSpan(
                            text: context.l10n.authLoginTitle,
                            style: context.type.bodySm.copyWith(
                                fontWeight: FontWeight.w800,
                                color: p.onSurface),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ));
      },
    );
  }

  Widget _field({
    required AppPalette p,
    required String label,
    required TextEditingController controller,
    String? hint,
    TextInputType? keyboardType,
    String? autofill,
    TextCapitalization capitalization = TextCapitalization.none,
    FormFieldValidator<String>? validator,
    bool last = false,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: context.type.label,
        ),
        const SizedBox(height: 6),
        TextFormField(
          controller: controller,
          keyboardType: keyboardType,
          autocorrect: false,
          textCapitalization: capitalization,
          autofillHints: autofill == null ? null : [autofill],
          textInputAction: last ? TextInputAction.done : TextInputAction.next,
          onFieldSubmitted: last ? (_) => _submit() : null,
          validator: validator,
          style: context.type.button.copyWith(fontWeight: FontWeight.w400),
          decoration: InputDecoration(
            isDense: true,
            hintText: hint,
            hintStyle: context.type.button
                .copyWith(fontWeight: FontWeight.w400, color: p.ink3),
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
            errorBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(11),
              borderSide: BorderSide(color: p.danger),
            ),
            focusedErrorBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(11),
              borderSide: BorderSide(color: p.danger),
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
    final base = context.type.label
        .copyWith(fontWeight: FontWeight.w400, height: 1.6, color: p.ink3);
    final link = context.type.label.copyWith(height: 1.6, color: p.primary);
    return Wrap(
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        Text(context.l10n.authRegisterLegalPrefix, style: base),
        Semantics(
          button: true,
          link: true,
          child: InkWell(
            onTap: () => openLegal(kPrivacyUrl),
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 44),
              child: Align(
                  widthFactor: 1,
                  child: Text(context.l10n.authPrivacyPolicy, style: link)),
            ),
          ),
        ),
        Text(context.l10n.authLegalAnd, style: base),
        Semantics(
          button: true,
          link: true,
          child: InkWell(
            onTap: () => openLegal(kTermsUrl),
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 44),
              child: Align(
                  widthFactor: 1,
                  child: Text(context.l10n.authUserAgreement, style: link)),
            ),
          ),
        ),
        Text(context.l10n.authRegisterLegalSuffix, style: base),
      ],
    );
  }
}
