import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/di/locator.dart';
import '../../../../core/network/api_error.dart';
import '../../../../core/theme/app_theme.dart';
import '../../data/auth_repository.dart';
import '../../logic/otp_cubit.dart';

/// Kod hane sayisi.
const kOtpLength = 6;

/// Yeniden gonderme bekleme suresi (sn).
const kOtpResendCooldown = 60;

/// Kutuya yazilan/yapistirilan metinden yalniz rakamlari alir (en fazla
/// [kOtpLength]). "123 456", "Kod: 123456" gibi yapistirmalar da calisir.
String otpDigits(String text) {
  final d = text.replaceAll(RegExp(r'\D'), '');
  return d.length > kOtpLength ? d.substring(0, kOtpLength) : d;
}

/// Paylasilan OTP dogrulama formu (web + mobil ayni formu kullanir).
///
/// 6 kutu: yapistirma / otomatik doldurma (oneTimeCode) rakamlari kutulara
/// dagitir, bos kutuda geri silme onceki kutuya gecer, 6 hane tamamlaninca
/// kendiliginden dogrulanir. "Tekrar gonder" 60 sn kilitlidir.
class OtpForm extends StatefulWidget {
  const OtpForm({super.key, required this.email});

  final String email;

  @override
  State<OtpForm> createState() => _OtpFormState();
}

class _OtpFormState extends State<OtpForm> {
  final List<TextEditingController> _boxes =
      List.generate(kOtpLength, (_) => TextEditingController());
  late final List<FocusNode> _nodes = List.generate(
      kOtpLength, (i) => FocusNode(onKeyEvent: (_, e) => _onKey(i, e)));

  Timer? _timer;
  int _cooldown = kOtpResendCooldown; // kod az once gonderildi
  bool _resending = false;

  String get _code => _boxes.map((c) => c.text).join();
  bool get _complete => _code.length == kOtpLength;

  @override
  void initState() {
    super.initState();
    for (var i = 0; i < kOtpLength; i++) {
      final i0 = i;
      _nodes[i].addListener(() {
        // Odaklanan kutunun icerigi secilsin: yazilan rakam eskisinin yerine gecer.
        if (_nodes[i0].hasFocus) {
          final c = _boxes[i0];
          c.selection =
              TextSelection(baseOffset: 0, extentOffset: c.text.length);
        }
        if (mounted) setState(() {});
      });
    }
    _startCooldown();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _nodes.first.requestFocus();
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    for (final c in _boxes) {
      c.dispose();
    }
    for (final n in _nodes) {
      n.dispose();
    }
    super.dispose();
  }

  void _startCooldown() {
    _timer?.cancel();
    setState(() => _cooldown = kOtpResendCooldown);
    _timer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (!mounted) return t.cancel();
      setState(() => _cooldown--);
      if (_cooldown <= 0) t.cancel();
    });
  }

  /// Bos kutuda geri silme: onceki kutuya gec ve onu temizle.
  KeyEventResult _onKey(int i, KeyEvent e) {
    if (e is! KeyDownEvent && e is! KeyRepeatEvent) {
      return KeyEventResult.ignored;
    }
    if (e.logicalKey == LogicalKeyboardKey.backspace &&
        _boxes[i].text.isEmpty &&
        i > 0) {
      _boxes[i - 1].clear();
      _nodes[i - 1].requestFocus();
      setState(() {});
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  void _onBoxChanged(int i, String v) {
    var digits = otpDigits(v);
    // Dolu kutuda imlec sonda/basta iken tek rakam yazildi: yeni rakam kalir.
    final sel = _boxes[i].selection.baseOffset;
    if (digits.length == 2 && v.length == 2) {
      digits = sel <= 1 ? digits[0] : digits[1];
    }
    if (digits.length > 1) {
      // Yapistirma / otomatik doldurma: rakamlari bu kutudan itibaren dagit.
      // 6 hanelik tam kod geldiyse bastan yaz.
      final start = digits.length == kOtpLength ? 0 : i;
      for (var j = 0; j < digits.length && start + j < kOtpLength; j++) {
        _boxes[start + j].text = digits[j];
      }
      final next = (start + digits.length).clamp(0, kOtpLength - 1);
      _nodes[next].requestFocus();
    } else {
      if (_boxes[i].text != digits) _boxes[i].text = digits;
      if (digits.isNotEmpty && i < kOtpLength - 1) {
        _nodes[i + 1].requestFocus();
      }
    }
    setState(() {});
    if (_complete) _submit();
  }

  void _submit() {
    final code = _code;
    if (code.length != kOtpLength) return;
    final cubit = context.read<OtpCubit>();
    if (cubit.state.status == OtpStatus.loading) return;
    FocusScope.of(context).unfocus();
    cubit.verify(email: widget.email, code: code);
  }

  Future<void> _resend() async {
    if (_resending || _cooldown > 0) return;
    setState(() => _resending = true);
    try {
      await sl<AuthRepository>().requestOtp(widget.email);
      if (!mounted) return;
      for (final c in _boxes) {
        c.clear();
      }
      _nodes.first.requestFocus();
      _startCooldown();
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(const SnackBar(
            content: Text('Yeni kod e-posta adresine gönderildi')));
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(apiErrorMessage(e))));
    } finally {
      if (mounted) setState(() => _resending = false);
    }
  }

  Widget _box(int i, AppPalette p, bool enabled) {
    final active = _nodes[i].hasFocus || _boxes[i].text.isNotEmpty;
    return SizedBox(
      height: 52,
      child: TextField(
        controller: _boxes[i],
        focusNode: _nodes[i],
        enabled: enabled,
        keyboardType: TextInputType.number,
        textInputAction:
            i == kOtpLength - 1 ? TextInputAction.done : TextInputAction.next,
        // Yalniz ilk kutu otomatik doldurma alir; gelen kod dagitilir.
        autofillHints: i == 0 ? const [AutofillHints.oneTimeCode] : null,
        // maxLength yok: yapistirilan kodun tamami onChanged'e ulassin.
        inputFormatters: [FilteringTextInputFormatter.digitsOnly],
        textAlign: TextAlign.center,
        onChanged: (v) => _onBoxChanged(i, v),
        onSubmitted: (_) => _submit(),
        style: TextStyle(
          fontSize: 20,
          fontWeight: FontWeight.w800,
          color: p.onSurface,
        ),
        decoration: InputDecoration(
          counterText: '',
          filled: true,
          fillColor: p.surfaceAlt,
          contentPadding: EdgeInsets.zero,
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(11),
            borderSide: BorderSide(color: active ? p.primary : p.line2),
          ),
          disabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(11),
            borderSide: BorderSide(color: p.line2),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(11),
            borderSide: BorderSide(color: p.primary, width: 1.4),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    // Hata mesaji OtpPage'de SnackBar ile gosterilir; kutular korunur,
    // duzeltilip tamamlaninca yeniden otomatik dogrulanir.
    return BlocBuilder<OtpCubit, OtpState>(
      builder: (context, state) {
        final loading = state.status == OtpStatus.loading;
        final canVerify = _complete && !loading;
        return AutofillGroup(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              Semantics(
                label: '$kOtpLength haneli doğrulama kodu',
                child: Row(
                  children: List.generate(
                    kOtpLength,
                    (i) => Expanded(
                      child: Padding(
                        padding:
                            EdgeInsets.only(right: i < kOtpLength - 1 ? 8 : 0),
                        child: _box(i, p, !loading),
                      ),
                    ),
                  ),
                ),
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
                  onPressed: canVerify ? _submit : null,
                  child: loading
                      ? SizedBox(
                          height: 22,
                          width: 22,
                          child: CircularProgressIndicator(
                              strokeWidth: 2, color: p.onPrimary))
                      : const Text('Doğrula'),
                ),
              ),
              const SizedBox(height: 8),
              Center(
                child: TextButton(
                  onPressed: _cooldown > 0 || _resending ? null : _resend,
                  child: _resending
                      ? const SizedBox(
                          height: 18,
                          width: 18,
                          child: CircularProgressIndicator(strokeWidth: 2))
                      : Text(
                          _cooldown > 0
                              ? 'Kod gelmedi mi? $_cooldown sn sonra tekrar gönder'
                              : 'Kod gelmedi mi? Tekrar gönder',
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                            color: _cooldown > 0 ? p.ink3 : p.primary,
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
