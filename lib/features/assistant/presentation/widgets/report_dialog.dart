import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../core/widgets/hanio_ui.dart';
import '../../../../l10n/l10n.dart';
import '../../logic/assistant_cubit.dart';
import '../../logic/assistant_failure.dart';

/// Yanitin altindaki "Yanıtı bildir": neden + istege bagli not, uygulamadan
/// cikmadan gelistiriciye gider. Ayni yanit yeniden bildirilince guncellenir.
class ReportButton extends StatelessWidget {
  const ReportButton(this.entry, {super.key});

  final AssistantEntry entry;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final p = context.palette;
    final sent = context.select(
        (AssistantCubit c) => c.state.reports.containsKey(entry.requestId));
    return TextButton.icon(
      style: TextButton.styleFrom(
          foregroundColor: p.ink3,
          minimumSize: const Size(48, 44),
          padding: const EdgeInsets.only(right: 8)),
      onPressed: () => _open(context),
      icon: Icon(sent ? Icons.check : Icons.flag_outlined, size: 16),
      label: Text(sent ? l.assistantReported : l.assistantReport,
          style: context.type.bodySm.copyWith(color: p.ink3)),
    );
  }

  Future<void> _open(BuildContext context) async {
    final cubit = context.read<AssistantCubit>();
    final messenger = ScaffoldMessenger.of(context);
    final text = context.l10n.assistantReportSent;
    final ok = await showDialog<bool>(
        context: context,
        builder: (_) =>
            _ReportDialog(cubit: cubit, requestId: entry.requestId));
    if (ok == true) messenger.showSnackBar(SnackBar(content: Text(text)));
  }
}

class _ReportDialog extends StatefulWidget {
  const _ReportDialog({required this.cubit, required this.requestId});

  final AssistantCubit cubit;
  final String requestId;

  @override
  State<_ReportDialog> createState() => _ReportDialogState();
}

class _ReportDialogState extends State<_ReportDialog> {
  late final _before = widget.cubit.state.reports[widget.requestId];
  late ReportReason? _reason = _before?.reason;
  late final _note = TextEditingController(text: _before?.note);
  bool _sending = false;
  String? _error;

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    final l = context.l10n;
    final reason = _reason;
    if (reason == null) {
      setState(() => _error = l.assistantReportPickReason);
      return;
    }
    setState(() {
      _sending = true;
      _error = null;
    });
    final failure = await widget.cubit
        .report(widget.requestId, (reason: reason, note: _note.text.trim()));
    if (!mounted) return;
    if (failure == null) return Navigator.of(context).pop(true);
    setState(() {
      _sending = false;
      _error = switch (failure) {
        AssistantFailure.network => l.assistantNoticeFailedNetwork,
        AssistantFailure.session => l.assistantErrorSession,
        AssistantFailure.disabled => l.assistantErrorDisabled,
        AssistantFailure.rateLimited => l.assistantReportRateLimited,
        // Eski API (uc yok) ya da yanit artik sunucuda degil.
        AssistantFailure.unavailable => l.assistantReportUnavailable,
        _ => l.assistantReportFailed,
      };
    });
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final p = context.palette;
    // Istek surerken kapanmasin: sonucu burada gosterilir.
    return PopScope(
      canPop: !_sending,
      child: AlertDialog(
        title: Text(l.assistantReport),
        content: SingleChildScrollView(
          child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                RadioGroup<ReportReason>(
                  groupValue: _reason,
                  onChanged: (v) {
                    if (v != null && !_sending) {
                      setState(() {
                        _reason = v;
                        _error = null;
                      });
                    }
                  },
                  child: Column(children: [
                    for (final r in ReportReason.values)
                      RadioListTile<ReportReason>(
                          value: r,
                          enabled: !_sending,
                          contentPadding: EdgeInsets.zero,
                          horizontalTitleGap: 4,
                          title: Text(
                              switch (r) {
                                ReportReason.wrong => l.assistantReportWrong,
                                ReportReason.offensive =>
                                  l.assistantReportOffensive,
                                ReportReason.other => l.assistantReportOther,
                              },
                              style: context.type.body)),
                  ]),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: _note,
                  enabled: !_sending,
                  minLines: 2,
                  maxLines: 4,
                  maxLength: kAssistantReportNoteMax,
                  textCapitalization: TextCapitalization.sentences,
                  decoration: InputDecoration(labelText: l.assistantReportNote),
                ),
                const SizedBox(height: 8),
                Text(l.assistantReportInfo,
                    style: context.type.bodySm.copyWith(color: p.ink2)),
                if (_error case final e?) ...[
                  const SizedBox(height: 12),
                  Semantics(
                      liveRegion: true,
                      child: Text(e,
                          style:
                              context.type.bodySm.copyWith(color: p.danger))),
                ],
              ]),
        ),
        actions: [
          TextButton(
              onPressed: _sending ? null : () => Navigator.of(context).pop(),
              child: Text(l.commonCancelForm)),
          HanioButton(l.assistantSend, loading: _sending, onPressed: _send),
        ],
      ),
    );
  }
}
