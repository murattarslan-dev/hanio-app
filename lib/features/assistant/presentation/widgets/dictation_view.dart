import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../core/widgets/hanio_ui.dart';
import '../../../../l10n/l10n.dart';
import '../../data/speech_input.dart';
import '../../logic/assistant_cubit.dart' show kAssistantMessageMax;
import '../../logic/dictation_cubit.dart';
import '../../logic/icon_motion.dart';
import 'assistant_icon.dart';

/// Dinleme ekrani: canli metin, "Vazgeç" / "Gönder". Metin yalniz "Gönder" ile
/// gider.
class DictationView extends StatelessWidget {
  const DictationView(
      {super.key, required this.onCancel, required this.onSend});

  final VoidCallback onCancel;
  final VoidCallback onSend;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final p = context.palette;
    final s = context.watch<DictationCubit>().state;
    final active = s.phase == DictationPhase.listening ||
        s.phase == DictationPhase.starting;
    final tooLong = s.text.length > kAssistantMessageMax;
    final status = switch (s.phase) {
      DictationPhase.starting => l.assistantListenStarting,
      DictationPhase.listening => l.assistantListening,
      _ => l.assistantListenPaused,
    };
    // Hata ya da "duyamadim" notu; konusma metni varsa metnin altinda.
    final note = tooLong
        ? l.assistantTooLong(kAssistantMessageMax)
        : switch (s.phase) {
            DictationPhase.failed => _issueText(l, s.issue),
            DictationPhase.paused when s.text.isEmpty =>
              l.assistantListenNothing,
            _ => null,
          };
    // Desteklenmeyen cihazda yeniden denemenin anlami yok.
    final canResume = !active &&
        s.issue != SpeechIssue.unsupported &&
        s.issue != SpeechIssue.language;
    return Column(children: [
      Expanded(
        child: LayoutBuilder(
          builder: (context, c) => SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: BoxConstraints(
                  minHeight: (c.maxHeight - 48).clamp(0, double.infinity)),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 560),
                  child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const SizedBox(height: 12),
                        AssistantIcon(
                            size: 128,
                            decorative: true,
                            mood: active
                                ? AssistantMood.listening
                                : AssistantMood.idle),
                        const SizedBox(height: 28),
                        Semantics(
                          liveRegion: true,
                          child: Text(status,
                              style: context.type.body.copyWith(
                                  fontWeight: FontWeight.w800,
                                  color: p.primaryInk)),
                        ),
                        const SizedBox(height: 20),
                        if (s.text.isNotEmpty || active)
                          Text(
                              s.text.isEmpty ? l.assistantListenPrompt : s.text,
                              textAlign: TextAlign.center,
                              style: context.type.display.copyWith(
                                  height: 1.3,
                                  color: s.text.isEmpty ? p.ink3 : null)),
                        if (note != null) ...[
                          const SizedBox(height: 12),
                          Text(note,
                              textAlign: TextAlign.center,
                              style: context.type.body.copyWith(
                                  height: 1.4,
                                  color: tooLong ? p.danger : p.ink2)),
                        ],
                        if (canResume) ...[
                          const SizedBox(height: 12),
                          TextButton.icon(
                              style: TextButton.styleFrom(
                                  foregroundColor: p.primaryInk,
                                  minimumSize: const Size(48, 48)),
                              onPressed: context.read<DictationCubit>().resume,
                              icon: const Icon(Icons.mic_none, size: 20),
                              label: Text(s.text.isEmpty
                                  ? l.commonRetry
                                  : l.assistantListenContinue)),
                        ],
                      ]),
                ),
              ),
            ),
          ),
        ),
      ),
      HanioBottomBar(
        child: Center(
          heightFactor: 1,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 560),
            child: Row(children: [
              Expanded(
                  child: HanioButton(l.commonCancelForm,
                      tone: HanioTone.neutral,
                      expand: true,
                      onPressed: onCancel)),
              const SizedBox(width: 10),
              Expanded(
                  child: HanioButton(l.assistantSend,
                      expand: true,
                      onPressed:
                          s.text.trim().isEmpty || tooLong ? null : onSend)),
            ]),
          ),
        ),
      ),
    ]);
  }

  static String _issueText(AppLocalizations l, SpeechIssue? issue) =>
      switch (issue) {
        SpeechIssue.denied => l.assistantListenDenied,
        SpeechIssue.unsupported => l.assistantListenUnsupported,
        SpeechIssue.network => l.assistantListenNetwork,
        SpeechIssue.language => l.assistantListenLanguage,
        SpeechIssue.other || null => l.assistantListenFailed,
      };
}
