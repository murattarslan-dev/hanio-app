import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/di/locator.dart';
import '../../../../core/theme/app_theme.dart';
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
  final List<TextEditingController> _boxes =
      List.generate(6, (_) => TextEditingController());
  final List<FocusNode> _nodes = List.generate(6, (_) => FocusNode());

  @override
  void initState() {
    super.initState();
    for (final n in _nodes) {
      n.addListener(() => setState(() {}));
    }
  }

  @override
  void dispose() {
    _code.dispose();
    for (final c in _boxes) {
      c.dispose();
    }
    for (final n in _nodes) {
      n.dispose();
    }
    super.dispose();
  }

  void _syncCode() {
    _code.text = _boxes.map((c) => c.text).join();
  }

  void _onBoxChanged(int i, String v) {
    if (v.isNotEmpty && i < 5) {
      _nodes[i + 1].requestFocus();
    } else if (v.isEmpty && i > 0) {
      _nodes[i - 1].requestFocus();
    }
    _syncCode();
  }

  Future<void> _resend() async {
    try {
      await sl<AuthRepository>().requestOtp(widget.email);
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('Kod tekrar gonderildi')));
    } catch (_) {}
  }

  Widget _box(int i, AppPalette p) {
    final active = _nodes[i].hasFocus || _boxes[i].text.isNotEmpty;
    return SizedBox(
      height: 52,
      child: TextField(
        controller: _boxes[i],
        focusNode: _nodes[i],
        keyboardType: TextInputType.number,
        maxLength: 1,
        textAlign: TextAlign.center,
        onChanged: (v) => _onBoxChanged(i, v),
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
    return BlocBuilder<OtpCubit, OtpState>(
      builder: (context, state) {
        final loading = state.status == OtpStatus.loading;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: List.generate(
                6,
                (i) => Expanded(
                  child: Padding(
                    padding: EdgeInsets.only(right: i < 5 ? 8 : 0),
                    child: _box(i, p),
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
                        .read<OtpCubit>()
                        .verify(email: widget.email, code: _code.text.trim()),
                child: loading
                    ? const SizedBox(
                        height: 22,
                        width: 22,
                        child: CircularProgressIndicator(strokeWidth: 2))
                    : const Text('Dogrula'),
              ),
            ),
            const SizedBox(height: 8),
            Center(
              child: TextButton(
                onPressed: _resend,
                child: Text(
                  'Kod gelmedi mi? Tekrar gonder',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: p.ink3,
                  ),
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}
