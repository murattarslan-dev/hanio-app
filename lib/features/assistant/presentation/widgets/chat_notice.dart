import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/legal_links.dart';
import '../../../../core/widgets/hanio_ui.dart';
import '../../../../l10n/l10n.dart';
import '../../logic/assistant_cubit.dart';
import '../../logic/assistant_failure.dart';
import 'assistant_icon.dart';

/// Saklama suresi metinde: tam ay ise ay, degilse gun; 0 ise null (suresiz cumle).
String? noticePeriod(AppLocalizations l, int days) => days <= 0
    ? null
    : days % 30 == 0
        ? l.assistantNoticeMonths(days ~/ 30)
        : l.assistantNoticeDays(days);

/// Sohbet ekranina ilk giris: sohbetlerin saklandigi bilgisi. Kabul edilene
/// kadar karsilama ve mesaj alani yerine durur; geri dugmesi serbesttir.
class ChatNotice extends StatelessWidget {
  const ChatNotice({super.key});

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final p = context.palette;
    final (notice, accepting, failure) = context.select((AssistantCubit c) =>
        (c.state.notice, c.state.accepting, c.state.noticeFailure));
    final period = noticePeriod(l, notice?.retentionDays ?? 0);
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
                      child: AssistantIcon(size: 64, decorative: true)),
                  const SizedBox(height: 8),
                  Semantics(
                      header: true,
                      child: Text(l.assistantNoticeTitle,
                          style: context.type.display)),
                  for (final t in [
                    period == null
                        ? l.assistantNoticeStorageNoPeriod
                        : l.assistantNoticeStorage(period),
                    l.assistantNoticePurpose,
                    l.assistantNoticeAi,
                    l.assistantNoticePrivate,
                  ]) ...[
                    const SizedBox(height: 12),
                    Text(t, style: context.type.body.copyWith(color: p.ink2)),
                  ],
                  const SizedBox(height: 8),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: TextButton(
                        style: TextButton.styleFrom(
                            padding: EdgeInsets.zero,
                            minimumSize: const Size(48, 48)),
                        onPressed: () => openLegal(kPrivacyUrl),
                        child: Text(l.assistantNoticePrivacy)),
                  ),
                  if (failure != null) ...[
                    const SizedBox(height: 4),
                    Semantics(
                      liveRegion: true,
                      child: Text(
                          switch (failure) {
                            AssistantFailure.network =>
                              l.assistantNoticeFailedNetwork,
                            AssistantFailure.session => l.assistantErrorSession,
                            _ => l.assistantNoticeFailed,
                          },
                          style: context.type.bodySm.copyWith(color: p.danger)),
                    ),
                  ],
                  const SizedBox(height: 12),
                  HanioButton(l.assistantNoticeAccept,
                      expand: true,
                      loading: accepting,
                      onPressed: context.read<AssistantCubit>().acceptNotice),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
