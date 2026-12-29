import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../core/widgets/hanio_ui.dart';
import '../../../../l10n/l10n.dart';
import '../../../auth/logic/auth_cubit.dart';
import '../../logic/dictation_cubit.dart';
import 'assistant_icon.dart';

/// Bos sohbet: selamlama + dort ornek. Ornek yalniz metin alanina yazilir,
/// gonderilmez.
class ChatWelcome extends StatelessWidget {
  const ChatWelcome({super.key, required this.onExample});
  final ValueChanged<String> onExample;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final p = context.palette;
    final mic = context.select((DictationCubit c) => c.state.supported);
    final name = context
        .select((AuthCubit c) => c.state.user?.name ?? '')
        .trim()
        .split(RegExp(r'\s+'))
        .first;
    final examples = [
      (l.assistantExamplePaymentTitle, l.assistantExamplePayment),
      (l.assistantExampleQuoteTitle, l.assistantExampleQuote),
      (l.assistantExampleBalanceTitle, l.assistantExampleBalance),
      (l.assistantExampleDayTitle, l.assistantExampleDay),
    ];
    return LayoutBuilder(
      builder: (context, c) => SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 28, 16, 16),
        child: ConstrainedBox(
          constraints: BoxConstraints(
              minHeight: (c.maxHeight - 44).clamp(0, double.infinity)),
          child: Align(
            alignment: Alignment.bottomCenter,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 720),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.end,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Align(
                      alignment: Alignment.centerLeft,
                      child: AssistantIcon(size: 64)),
                  const SizedBox(height: 8),
                  Text(
                      name.isEmpty
                          ? l.assistantGreetingNoName
                          : l.assistantGreeting(name),
                      style: context.type.display),
                  const SizedBox(height: 8),
                  Text(mic ? l.assistantIntro : l.assistantIntroTextOnly,
                      style: context.type.body.copyWith(color: p.ink2)),
                  const SizedBox(height: 20),
                  for (final (title, text) in examples) ...[
                    _Example(
                        title: title,
                        text: l.assistantQuoted(text),
                        onTap: () => onExample(text)),
                    const SizedBox(height: 8),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Example extends StatelessWidget {
  const _Example(
      {required this.title, required this.text, required this.onTap});
  final String title;
  final String text;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final radius = BorderRadius.circular(HanioScale.boxRadius);
    return Material(
      color: p.surface,
      shape: RoundedRectangleBorder(
          borderRadius: radius, side: BorderSide(color: p.line)),
      child: InkWell(
        borderRadius: radius,
        onTap: onTap,
        child: Semantics(
          button: true,
          child: Container(
            constraints: const BoxConstraints(minHeight: 60),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: context.type.button),
                Text(text, style: context.type.bodySm),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
