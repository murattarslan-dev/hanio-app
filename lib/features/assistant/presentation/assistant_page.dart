import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/responsive/responsive_layout.dart';
import '../../../core/shell/shell_actions.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/confirm_dialog.dart';
import '../../../core/widgets/hanio_ui.dart';
import '../../../l10n/l10n.dart';
import '../../auth/logic/auth_cubit.dart';
import '../data/speech_input.dart';
import '../logic/assistant_cubit.dart';
import '../logic/assistant_failure.dart';
import '../logic/dictation_cubit.dart';
import 'widgets/chat_entries.dart';
import 'widgets/chat_notice.dart';
import 'widgets/chat_welcome.dart';
import 'widgets/dictation_view.dart';

/// Asistan sohbeti. Sohbetin kendisi uygulama genelindeki [AssistantCubit]'te
/// durur; burada yalniz mikrofon ve yazilan metin yasar.
class AssistantPage extends StatelessWidget {
  const AssistantPage({super.key, this.speechInput});

  /// Testlerde sahte mikrofon.
  final SpeechInput? speechInput;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final enabled = context
        .select((AuthCubit c) => c.state.user?.assistantEnabled ?? false);
    if (!enabled) {
      return Scaffold(
        body: Center(
          child: HanioEmptyState(
              icon: Icons.forum_outlined,
              title: l.assistantDisabledTitle,
              subtitle: l.assistantDisabledText),
        ),
      );
    }
    return BlocProvider(
      create: (_) => DictationCubit(speechInput ?? DeviceSpeechInput())..load(),
      child: const _Chat(),
    );
  }
}

class _Chat extends StatefulWidget {
  const _Chat();

  @override
  State<_Chat> createState() => _ChatState();
}

class _ChatState extends State<_Chat> {
  late final AssistantCubit _chat = context.read<AssistantCubit>();
  late final DictationCubit _mic = context.read<DictationCubit>();
  late final AppLifecycleListener _lifecycle;
  late final _input = TextEditingController(text: _chat.draft);
  final _focus = FocusNode();
  final _scroll = ScrollController();

  /// Kart baska bir ekrani actiysa (bu sayfa altta durur) ses calmaz.
  bool _covered = false;
  bool _background = false;

  @override
  void initState() {
    super.initState();
    _input.addListener(() => _chat.draft = _input.text);
    _chat.enter();
    _syncAudio();
    // `inactive` degil: izin penceresi de uygulamayi inactive yapar.
    _lifecycle = AppLifecycleListener(onStateChange: (s) {
      final was = _background;
      _background =
          s == AppLifecycleState.hidden || s == AppLifecycleState.paused;
      if (_background) _mic.pause();
      // Arka plandayken yanit gelmis, kayit iptal edilmis olabilir.
      if (was && !_background) _chat.loadStatus();
      _syncAudio();
    });
    _toEnd(animate: false);
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    // Agac kilitliyken durum yayinlanmasin (kabuk da dinliyor olabilir).
    scheduleMicrotask(_chat.leave);
    _input.dispose();
    _focus.dispose();
    _scroll.dispose();
    super.dispose();
  }

  void _syncAudio() =>
      _chat.allowAudio(!_covered && !_background && !_mic.state.open);

  void _toEnd({bool animate = true, int tries = 8}) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_scroll.hasClients) return;
      final end = _scroll.position.maxScrollExtent;
      if (animate && !MediaQuery.disableAnimationsOf(context)) {
        _scroll.animateTo(end,
            duration: const Duration(milliseconds: 250), curve: Curves.easeOut);
      } else {
        // Uzun sohbette liste sonu, satirlar cizildikce kesinlesir.
        final settled = _scroll.offset == end;
        _scroll.jumpTo(end);
        if (!settled && tries > 0) {
          _toEnd(animate: false, tries: tries - 1);
          WidgetsBinding.instance.scheduleFrame();
        }
      }
    });
  }

  void _sendTyped() {
    if (_chat.send(_input.text)) _input.clear();
  }

  void _listen() {
    _focus.unfocus();
    // Once durum degissin ki calan ses mikrofona karismadan sussun.
    _mic.start();
    _syncAudio();
  }

  void _closeMic({required bool send}) {
    final text = _mic.finish();
    _syncAudio();
    // Bu arada baska bir istek suruyorsa metin kaybolmasin: alana yazilir.
    if (send && !_chat.send(text, voice: true)) _input.text = text;
  }

  Future<void> _open(Future<Object?> Function() push) async {
    _covered = true;
    _syncAudio();
    await push();
    if (!mounted) return;
    _covered = false;
    _syncAudio();
    // Acilan kayit orada iptal edilmis olabilir.
    await _chat.refresh();
  }

  void _useExample(String text) {
    _input.value = TextEditingValue(
        text: text, selection: TextSelection.collapsed(offset: text.length));
    _focus.requestFocus();
  }

  @override
  Widget build(BuildContext context) {
    final wide = isWide(context);
    final listening = context.select((DictationCubit c) => c.state.open);
    final (ready, pending) = context
        .select((AssistantCubit c) => (c.state.ready, c.state.noticePending));
    return Scaffold(
      body: MultiBlocListener(
        listeners: [
          BlocListener<AssistantCubit, AssistantState>(
              listenWhen: (a, b) => a.entries.length != b.entries.length,
              listener: (_, __) => _toEnd()),
          // Sunucudan gelen sohbet son mesajdan acilir.
          BlocListener<AssistantCubit, AssistantState>(
              listenWhen: (a, b) => !a.ready && b.ready,
              listener: (_, __) => _toEnd(animate: false)),
          // Sohbet acikken bilgilendirme cikti (yeni surum, baska kullanici).
          BlocListener<AssistantCubit, AssistantState>(
              listenWhen: (a, b) =>
                  (!a.noticePending && b.noticePending) ||
                  (a.ready && !b.ready),
              listener: (_, __) {
                _focus.unfocus();
                if (_mic.state.open) _closeMic(send: false);
                _chat.stopReading();
                // Yarim metin baska kullaniciya kalmaz.
                if (!_chat.state.ready) _input.clear();
              }),
        ],
        child: ShellAppBarActions(
          actions: () => [_NewChatButton(onPressed: _newChat)],
          // Dinlerken geri: once dinleme kapanir.
          child: PopScope(
            canPop: !listening,
            onPopInvokedWithResult: (didPop, _) {
              if (!didPop) _closeMic(send: false);
            },
            child: listening
                ? DictationView(
                    onCancel: () => _closeMic(send: false),
                    onSend: () => _closeMic(send: true))
                : Column(children: [
                    if (wide)
                      _centered(Padding(
                        padding: const EdgeInsets.fromLTRB(16, 16, 8, 0),
                        child: Row(children: [
                          Expanded(
                              child: Text(context.l10n.assistantTitle,
                                  style: context.type.headline)),
                          _NewChatButton(onPressed: _newChat),
                        ]),
                      )),
                    if (!ready)
                      const Expanded(child: _StatusGate())
                    else if (pending)
                      const Expanded(child: ChatNotice())
                    else ...[
                      const _UnavailableNotice(),
                      Expanded(child: _messages()),
                      _Composer(
                          controller: _input,
                          focus: _focus,
                          onSend: _sendTyped,
                          onMic: _listen),
                    ],
                  ]),
          ),
        ),
      ),
    );
  }

  /// "+": yarim is varsa once sorar. Sohbet sunucuda kapatilamazsa acik kalir.
  Future<void> _newChat() async {
    if (_mic.state.open) {
      final spoken = _mic.finish();
      _syncAudio();
      if (_input.text.trim().isEmpty) _input.text = spoken;
    }
    final l = context.l10n;
    if (_chat.unfinished case final work?) {
      final ok = await confirmAction(context,
          title: l.assistantUnfinishedTitle,
          message: switch (work) {
            UnfinishedWork.confirm => l.assistantUnfinishedConfirm,
            UnfinishedWork.awaiting => l.assistantUnfinishedAwaiting,
            UnfinishedWork.unanswered => l.assistantUnfinishedUnanswered,
            UnfinishedWork.draft => l.assistantUnfinishedDraft,
          },
          confirmLabel: l.assistantUnfinishedStart,
          cancelLabel: l.assistantUnfinishedBack);
      if (!ok || !mounted) return;
    }
    final done = await _chat.newChat();
    if (!mounted) return;
    if (done) {
      _input.clear();
    } else {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(l.assistantNewChatFailed)));
    }
  }

  Widget _messages() => BlocBuilder<AssistantCubit, AssistantState>(
        builder: (context, s) {
          if (s.entries.isEmpty) {
            return ChatWelcome(onExample: _useExample);
          }
          return ListView(
            controller: _scroll,
            padding: const EdgeInsets.fromLTRB(16, 20, 16, 16),
            children: [
              if (s.more)
                _centered(Padding(
                    padding: const EdgeInsets.only(bottom: 14),
                    child: Text(context.l10n.assistantOlderHidden,
                        textAlign: TextAlign.center,
                        style: context.type.bodySm))),
              for (final e in s.entries)
                _centered(Padding(
                  key: ValueKey(e.id),
                  padding: const EdgeInsets.only(bottom: 14),
                  child: switch (e) {
                    UserEntry() =>
                      UserMessage(e, last: e == s.entries.last, open: _open),
                    AssistantEntry() =>
                      AssistantMessage(e, state: s, open: _open),
                  },
                )),
              if (s.sending) _centered(const ThinkingRow()),
            ],
          );
        },
      );
}

/// Genis ekranda sohbet ortada, okunur genislikte.
Widget _centered(Widget child) => Center(
    child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 720),
        child: SizedBox(width: double.infinity, child: child)));

/// "+": yalniz konusma varken; yanit beklenirken kilitli.
class _NewChatButton extends StatelessWidget {
  const _NewChatButton({required this.onPressed});
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final (empty, locked) = context.select((AssistantCubit c) =>
        (c.state.entries.isEmpty, c.state.sending || c.state.closing));
    if (empty) return const SizedBox.shrink();
    return IconButton(
        tooltip: context.l10n.assistantNewChat,
        icon: const Icon(Icons.add),
        // Teal seritte de (beyaz ikon) genis zeminde de soluk ama gorunur.
        disabledColor: IconTheme.of(context).color?.withValues(alpha: 0.5),
        onPressed: locked ? null : onPressed);
  }
}

/// Durum ve sunucudaki sohbet ilk kez okunurken: bos sohbet gosterilmez.
class _StatusGate extends StatelessWidget {
  const _StatusGate();

  @override
  Widget build(BuildContext context) {
    final f = context.select((AssistantCubit c) => c.state.statusFailure);
    if (f == null) return const Center(child: CircularProgressIndicator());
    final l = context.l10n;
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(16, 48, 16, 16),
      child: HanioError(
          message: switch (f) {
            AssistantFailure.network => l.assistantNoticeFailedNetwork,
            AssistantFailure.session => l.assistantErrorSession,
            AssistantFailure.disabled => l.assistantErrorDisabled,
            _ => l.assistantStatusFailed,
          },
          onRetry: context.read<AssistantCubit>().loadStatus),
    );
  }
}

class _UnavailableNotice extends StatelessWidget {
  const _UnavailableNotice();

  @override
  Widget build(BuildContext context) {
    if (context.select((AssistantCubit c) => c.state.available)) {
      return const SizedBox.shrink();
    }
    final p = context.palette;
    return Container(
      width: double.infinity,
      color: p.accentBg,
      padding: const EdgeInsets.fromLTRB(16, 4, 8, 4),
      child: Row(children: [
        Expanded(
            child: Text(context.l10n.assistantUnavailableNotice,
                style: context.type.bodySm.copyWith(color: p.accentInk))),
        TextButton(
            style: TextButton.styleFrom(
                foregroundColor: p.accentInk, minimumSize: const Size(48, 48)),
            onPressed: context.read<AssistantCubit>().loadStatus,
            child: Text(context.l10n.commonRetry)),
      ]),
    );
  }
}

/// Mesaj alani + tek dugme: metin varsa gonder, yoksa mikrofon.
class _Composer extends StatelessWidget {
  const _Composer(
      {required this.controller,
      required this.focus,
      required this.onSend,
      required this.onMic});

  final TextEditingController controller;
  final FocusNode focus;
  final VoidCallback onSend;
  final VoidCallback onMic;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final p = context.palette;
    final mic = context.select((DictationCubit c) => c.state.supported);
    final sending = context.select((AssistantCubit c) => c.state.sending);
    return HanioBottomBar(
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
      child: _centered(
        Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
          Expanded(
            child: Semantics(
              label: l.assistantInputLabel,
              child: TextField(
                controller: controller,
                focusNode: focus,
                minLines: 1,
                maxLines: 4,
                // Duz metin turu: satir kayar ama Enter gonderir.
                keyboardType: TextInputType.text,
                textInputAction: TextInputAction.send,
                textCapitalization: TextCapitalization.sentences,
                inputFormatters: [
                  LengthLimitingTextInputFormatter(kAssistantMessageMax),
                ],
                style: context.type.body,
                decoration: InputDecoration(
                    hintText: mic
                        ? l.assistantInputHint
                        : l.assistantInputHintTextOnly),
                onEditingComplete: onSend,
              ),
            ),
          ),
          const SizedBox(width: 8),
          ValueListenableBuilder(
            valueListenable: controller,
            builder: (context, value, _) {
              final hasText = value.text.trim().isNotEmpty;
              final asMic = !hasText && mic;
              final onTap = sending
                  ? null
                  : hasText
                      ? onSend
                      : (mic ? onMic : null);
              return IconButton.filled(
                key: const ValueKey('assistant-send'),
                tooltip: asMic ? l.assistantMic : l.assistantSend,
                style: IconButton.styleFrom(
                  fixedSize: const Size.square(48),
                  backgroundColor: p.primary,
                  foregroundColor: p.onPrimary,
                  disabledBackgroundColor: p.surfaceAlt2,
                  disabledForegroundColor: p.ink3,
                  shape: RoundedRectangleBorder(
                      borderRadius:
                          BorderRadius.circular(HanioScale.boxRadius)),
                ),
                onPressed: onTap,
                icon: Icon(asMic ? Icons.mic_none : Icons.arrow_upward),
              );
            },
          ),
        ]),
      ),
    );
  }
}
