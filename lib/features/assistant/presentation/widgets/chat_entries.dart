import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../l10n/l10n.dart';
import '../../../activity/activity_module.dart';
import '../../data/assistant_cards.dart';
import '../../logic/assistant_cubit.dart';
import '../../logic/assistant_failure.dart';
import '../../logic/icon_motion.dart';
import 'assistant_icon.dart';
import 'chat_cards.dart';
import 'report_dialog.dart';

ButtonStyle _quietButton(AppPalette p) => TextButton.styleFrom(
    foregroundColor: p.primaryInk,
    minimumSize: const Size(48, 44),
    padding: const EdgeInsets.symmetric(horizontal: 10));

class UserMessage extends StatelessWidget {
  const UserMessage(this.entry,
      {super.key, required this.last, required this.open});

  final UserEntry entry;

  /// Yalniz son mesaj tekrar gonderilebilir.
  final bool last;
  final OpenRecord open;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final l = context.l10n;
    final failure = entry.failure;
    return Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
      Padding(
        padding: const EdgeInsets.only(left: 48),
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: p.primary,
            borderRadius: const BorderRadius.all(Radius.circular(18))
                .copyWith(bottomRight: const Radius.circular(4)),
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 11),
            child: Text(entry.request.message,
                style: context.type.body
                    .copyWith(color: p.onPrimary, height: 1.4)),
          ),
        ),
      ),
      if (failure != null) ...[
        const SizedBox(height: 6),
        Padding(
          padding: const EdgeInsets.only(left: 48),
          child: Semantics(
            liveRegion: true,
            child: Text(failure.message(l),
                textAlign: TextAlign.end,
                style: context.type.bodySm.copyWith(color: p.danger)),
          ),
        ),
        if (last && failure.retryable)
          TextButton(
              style: _quietButton(p),
              onPressed: () => context.read<AssistantCubit>().retry(entry.id),
              child: Text(l.commonRetry)),
        if (failure == AssistantFailure.interrupted)
          TextButton(
              style: _quietButton(p),
              onPressed: () => open(context.pushActivity),
              child: Text(l.assistantOpenActivity)),
      ],
    ]);
  }
}

class AssistantMessage extends StatelessWidget {
  const AssistantMessage(this.entry,
      {super.key, required this.state, required this.open});

  final AssistantEntry entry;
  final AssistantState state;
  final OpenRecord open;

  /// Ayni ozet hatirlatilmis olabilir: dugmeler yalniz son gorundugu yerde.
  ChatEntry? _lastWith(String id) => state.entries.lastWhere(
      (e) =>
          e is AssistantEntry &&
          e.answer.cards.any((c) => c is ConfirmCard && c.id == id),
      orElse: () => entry);

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final notice = state.speechNotice;
    // Ozeti kart gosterir; metinde tekrarlanmaz.
    final intro =
        entry.answer.cards.whereType<ConfirmCard>().firstOrNull?.intro ?? '';
    final text = intro.isEmpty ? entry.answer.reply : intro;
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      if (text.isNotEmpty)
        Semantics(
          liveRegion: entry == state.entries.last,
          child: Text(text, style: context.type.body.copyWith(height: 1.4)),
        ),
      if (state.speechAvailable && entry.readable) ...[
        const SizedBox(height: 8),
        _ReadControls(entry, reading: state.reading),
      ],
      if (notice != null && notice.entryId == entry.id)
        Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Text(notice.text,
                style: context.type.bodySm.copyWith(color: p.ink3))),
      for (final c in entry.answer.cards) ...[
        const SizedBox(height: 12),
        ChatCard(c,
            state: state,
            // Eski secimler kapanir: yalniz son yanittaki secenek islenir.
            choiceEnabled: entry == state.entries.last && !state.sending,
            confirmEnabled: c is ConfirmCard &&
                !state.sending &&
                !state.closing &&
                entry == _lastWith(c.id),
            open: open),
      ],
      // Yarida kalan yanitin metnini asistan degil uygulama yazar.
      if (!entry.partial) ReportButton(entry),
    ]);
  }
}

/// "Sesli oku" ya da okunurken ikon + "Durdur" / "Tamamını oku".
class _ReadControls extends StatelessWidget {
  const _ReadControls(this.entry, {required this.reading});

  final AssistantEntry entry;
  final Reading? reading;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final p = context.palette;
    final cubit = context.read<AssistantCubit>();
    final outlined = OutlinedButton.styleFrom(
        backgroundColor: p.surface,
        foregroundColor: p.primaryInk,
        minimumSize: const Size(48, 44),
        padding: const EdgeInsets.symmetric(horizontal: 16),
        side: BorderSide(color: p.line2),
        shape: const StadiumBorder());
    final r = reading;
    final a = entry.answer;
    final readAll = a.speechFull.isNotEmpty && a.speechFull != a.speech
        ? TextButton(
            style: _quietButton(p),
            onPressed: () => cubit.read(entry.id, full: true),
            child: Text(l.assistantReadAll))
        : null;
    if (r == null || r.entryId != entry.id) {
      return OutlinedButton(
          style: outlined,
          onPressed: () => cubit.read(entry.id),
          child: Text(l.assistantReadAloud));
    }
    return Wrap(
        spacing: 8,
        runSpacing: 4,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          AssistantIcon(
              size: 40,
              decorative: true,
              mood:
                  r.playing ? AssistantMood.speaking : AssistantMood.thinking),
          OutlinedButton(
              style: outlined,
              onPressed: cubit.stopReading,
              child: Text(l.assistantReadStop)),
          if (!r.full && readAll != null) readAll,
        ]);
  }
}

class ThinkingRow extends StatelessWidget {
  const ThinkingRow({super.key});

  @override
  Widget build(BuildContext context) => Semantics(
        liveRegion: true,
        child: Row(children: [
          const AssistantIcon(
              size: 40, decorative: true, mood: AssistantMood.thinking),
          const SizedBox(width: 10),
          Flexible(
              child: Text(context.l10n.assistantThinking,
                  style:
                      context.type.body.copyWith(color: context.palette.ink2))),
        ]),
      );
}
