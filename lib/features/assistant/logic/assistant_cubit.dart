import 'dart:async';

import 'package:bloc/bloc.dart';
import 'package:dio/dio.dart';

import '../../../core/network/api_error.dart';
import '../../../l10n/l10n.dart';
import '../data/assistant_cards.dart';
import '../data/assistant_repository.dart';
import '../data/audio_output.dart';
import 'assistant_failure.dart';
import 'chat_entry.dart';
import 'request_id.dart';
import 'saved_chat.dart';
import 'speech_text.dart';

export '../data/assistant_repository.dart'
    show AnswerReport, ReportReason, kAssistantReportNoteMax;
export 'chat_entry.dart';

/// API siniri: mesaj 1..2000 karakter.
const kAssistantMessageMax = 2000;

/// Sesli okunan yanit; [playing] degilse ses hazirlaniyor.
typedef Reading = ({String entryId, bool full, bool playing});

class AssistantState {
  const AssistantState(
      {this.entries = const [],
      this.more = false,
      this.sending = false,
      this.closing = false,
      this.ready = false,
      this.statusFailure,
      this.notice,
      this.accepting = false,
      this.noticeFailure,
      this.available = true,
      this.speechAvailable = false,
      this.reading,
      this.speechNotice,
      this.undoing = const {},
      this.undoErrors = const {},
      this.reports = const {}});

  final List<ChatEntry> entries;

  /// Sunucuda daha eski mesajlar da var (ekranda gosterilmiyor).
  final bool more;
  final bool sending;

  /// "+": sohbet sunucuda kapatiliyor.
  final bool closing;

  /// Durum ve sunucudaki sohbet bu kullanici icin en az bir kez okundu. Okunana
  /// kadar mesaj alani ve bos sohbet gosterilmez.
  final bool ready;

  /// Ilk durum ya da sohbet okunamadi ([ready] degilken "Tekrar dene").
  final AssistantFailure? statusFailure;
  final AssistantNotice? notice;
  final bool accepting;
  final AssistantFailure? noticeFailure;

  /// Bilgilendirme gosterilmeli: kabul edilene kadar mesaj yazilmaz.
  bool get noticePending => notice?.accepted == false;

  final bool available;
  final bool speechAvailable;
  final Reading? reading;

  /// Ses calinamadi: yanitin altinda sessiz not (sohbeti engellemez).
  final ({String entryId, String text})? speechNotice;

  /// Geri alinmakta olan / geri alinamayan kayitlar (kayit id'si).
  final Set<String> undoing;
  final Map<String, String> undoErrors;

  /// Bu ekrandan bildirilen yanitlar (`request_id`).
  final Map<String, AnswerReport> reports;

  AssistantState copyWith(
          {List<ChatEntry>? entries,
          bool? more,
          bool? sending,
          bool? closing,
          bool? ready,
          AssistantFailure? Function()? statusFailure,
          AssistantNotice? Function()? notice,
          bool? accepting,
          AssistantFailure? Function()? noticeFailure,
          bool? available,
          bool? speechAvailable,
          Reading? Function()? reading,
          ({String entryId, String text})? Function()? speechNotice,
          Set<String>? undoing,
          Map<String, String>? undoErrors,
          Map<String, AnswerReport>? reports}) =>
      AssistantState(
          entries: entries ?? this.entries,
          more: more ?? this.more,
          sending: sending ?? this.sending,
          closing: closing ?? this.closing,
          ready: ready ?? this.ready,
          statusFailure:
              statusFailure == null ? this.statusFailure : statusFailure(),
          notice: notice == null ? this.notice : notice(),
          accepting: accepting ?? this.accepting,
          noticeFailure:
              noticeFailure == null ? this.noticeFailure : noticeFailure(),
          available: available ?? this.available,
          speechAvailable: speechAvailable ?? this.speechAvailable,
          reading: reading == null ? this.reading : reading(),
          speechNotice:
              speechNotice == null ? this.speechNotice : speechNotice(),
          undoing: undoing ?? this.undoing,
          undoErrors: undoErrors ?? this.undoErrors,
          reports: reports ?? this.reports);
}

/// Asistan sohbeti. Uygulama boyunca tek ornek (main.dart): baska ekrana gidip
/// donunce sohbet durur. Kaynak sunucudur (`GET /assistant/conversation`):
/// uygulama yeniden acilinca, web yenilenince ve baska cihazda acik sohbet oradan
/// gelir. Cihazda yalniz bellektedir, diske yazilmaz; cikista ve kullanici /
/// sirket degisiminde [bindUser] ile bellekten silinir.
class AssistantCubit extends Cubit<AssistantState> {
  AssistantCubit(this._api, this._audio,
      {String Function()? newId,
      String Function()? newConversationId,
      this.pollEvery = const Duration(seconds: 3)})
      : _newId = newId ?? newRequestId,
        _newConversationId = newConversationId ?? newRequestId,
        super(const AssistantState());

  final AssistantRepository _api;
  final AudioOutput _audio;
  final String Function() _newId;
  final String Function() _newConversationId;

  /// Sunucuda suren istegin sonucu bu aralikla sorulur.
  final Duration pollEvery;

  /// Mesaj alanindaki gonderilmemis metin; ekrandan cikip donunce durur.
  String draft = '';

  /// API asistani kapali bulunca (403): kabuktaki bayrak yenilensin.
  void Function()? onDisabled;

  String? _user;
  bool _entered = false;

  // Durum istegi sirasi: kullanici degisince ve kabulden sonra eski yanit yazilmaz.
  int _status = 0;

  /// Sohbetin kimligi (`conversation_id`); [_clear] yenisini baslatir.
  late String _conversation = _newConversationId();

  // Yaniti bu ekranin istegi degil sunucu getirecek (yanit beklenirken kapanan
  // uygulama ya da baska cihaz): [_poll] ile sorulur.
  bool _waiting = false;

  // Sohbetin sunucuda kapanacagi an: dolunca sunucuya sorulur (karar onun).
  Timer? _idle;
  int _misses = 0;
  Timer? _poll;

  // Sohbet degisince artar: eski sohbetin gec gelen yaniti yeniye yazilmaz.
  int _chat = 0;
  int _read = 0;
  bool _audioAllowed = false;

  // ---- Oturum ----

  /// [key] = sirket + kullanici; oturum yoksa null.
  void bindUser(String? key) {
    if (key == _user) return;
    _user = key;
    _status++;
    _clear(const AssistantState());
    // Sohbet ekrani acikken degisti: bilgilendirme yeni kullanici icin sorulur.
    if (_entered && key != null) unawaited(loadStatus());
  }

  /// Sohbet ekrani acildi / kapandi.
  void enter() {
    _entered = true;
    // Ekran kurulurken durum yayinlanmasin.
    scheduleMicrotask(loadStatus);
  }

  void leave() {
    _entered = false;
    allowAudio(false);
  }

  UnfinishedWork? get unfinished => unfinishedWork(state.entries, draft);

  /// "+": sohbeti sunucuda kapatir, sonra bosaltir. false: acilamadi (yanit
  /// bekleniyor ya da sunucuya yazilamadi); sohbet oldugu gibi kalir, yoksa
  /// kapatilan sohbet sonraki acilista geri gelirdi.
  Future<bool> newChat() async {
    if (state.sending || state.closing) return false;
    // Bilgilendirme yoksa (eski API) sunucuda sohbet de yok.
    if (state.entries.isNotEmpty && state.notice != null) {
      final chat = _chat;
      emit(state.copyWith(closing: true));
      try {
        await _api.closeConversation(_conversation);
      } catch (e) {
        if (isClosed || chat != _chat) return false;
        if (!isMissingEndpoint(e)) {
          emit(state.copyWith(closing: false));
          if (assistantFailureOf(e) == AssistantFailure.disabled) {
            onDisabled?.call();
          }
          return false;
        }
      }
      if (isClosed || chat != _chat) return false;
    }
    _clear(_empty());
    return true;
  }

  /// Bos sohbet; durum ve bilgilendirme kalir.
  AssistantState _empty() => AssistantState(
      ready: state.ready,
      statusFailure: state.statusFailure,
      notice: state.notice,
      accepting: state.accepting,
      noticeFailure: state.noticeFailure,
      available: state.available,
      speechAvailable: state.speechAvailable);

  void _clear(AssistantState next, {bool keepDraft = false}) {
    _chat++;
    _conversation = _newConversationId();
    if (!keepDraft) draft = '';
    _idle?.cancel();
    _stopWaiting();
    _stopAudio();
    emit(next);
  }

  Future<void> loadStatus() async {
    if (isClosed) return;
    final run = ++_status;
    if (state.statusFailure != null) {
      emit(state.copyWith(statusFailure: () => null));
    }
    try {
      final s = await _api.status();
      if (isClosed || run != _status) return;
      if (s.notice?.accepted == true) {
        final f = await _restore();
        if (isClosed || run != _status) return;
        // Ilk acilista sohbet okunamadiysa bos sohbet gosterilmez (hata +
        // "Tekrar dene"); sonrakilerde ekrandaki sohbet kalir.
        if (f != null && !state.ready) {
          emit(state.copyWith(statusFailure: () => f));
          return;
        }
      }
      emit(state.copyWith(
          ready: true,
          notice: () => s.notice,
          available: s.available,
          speechAvailable: s.speechAvailable));
    } catch (e) {
      if (isClosed || run != _status) return;
      final f = assistantFailureOf(e);
      if (f == AssistantFailure.disabled) onDisabled?.call();
      // Uc yok (eski API): bilgilendirme de yok, ekran eskisi gibi acilir.
      if (!state.ready && !isMissingEndpoint(e)) {
        emit(state.copyWith(statusFailure: () => f));
        return;
      }
      // Baglanti hatasinda durum bilinmiyor: son bilinen kalir.
      if (f == AssistantFailure.network) return;
      emit(state.copyWith(
          ready: true, available: false, speechAvailable: false));
    }
  }

  /// "Anladim". Kabul sunucuya yazilinca sohbet acilir; yazilamazsa
  /// bilgilendirme hatayla birlikte kalir.
  Future<void> acceptNotice() async {
    final n = state.notice;
    if (n == null || n.accepted || state.accepting) return;
    final user = _user;
    emit(state.copyWith(accepting: true, noticeFailure: () => null));
    try {
      await _api.acceptNotice(n.version);
      if (isClosed || user != _user) return;
      final run = ++_status;
      // Onceki surumu kabul etmis kullanicinin acik sohbeti olabilir.
      final f = await _restore();
      if (isClosed || run != _status) return;
      emit(state.copyWith(
          accepting: false,
          ready: f == null,
          statusFailure: () => f,
          notice: () => (
                version: n.version,
                accepted: true,
                retentionDays: n.retentionDays
              )));
    } catch (e) {
      if (isClosed || user != _user) return;
      final f = assistantFailureOf(e);
      emit(state.copyWith(accepting: false, noticeFailure: () => f));
      if (f == AssistantFailure.disabled) onDisabled?.call();
      // Surum bu arada degismis olabilir: guncel metin okunur.
      if (f == AssistantFailure.invalid) await loadStatus();
    }
  }

  // ---- Sunucudaki sohbet ----

  /// Sohbetin ustune acilan kayit kapandi: kartlar guncel haliyle okunur.
  Future<void> refresh() async {
    if (state.ready && state.notice?.accepted == true) await _restore();
  }

  /// Acik sohbeti sunucudan okur ve ekrana isler. Donen: okuma hatasi. Bu
  /// ekranin kendi istegi surerken ya da arada sohbet degistiyse dokunmaz.
  Future<AssistantFailure?> _restore() async {
    bool busy() =>
        (state.sending && !_waiting) ||
        state.closing ||
        state.undoing.isNotEmpty;
    if (busy()) return null;
    final chat = _chat;
    final before = state.entries;
    final SavedChat saved;
    try {
      saved = await _api.conversation(_conversation);
    } catch (e) {
      if (isMissingEndpoint(e)) return null;
      final f = assistantFailureOf(e);
      if (!isClosed && chat == _chat && f == AssistantFailure.disabled) {
        onDisabled?.call();
      }
      return f;
    }
    if (isClosed ||
        chat != _chat ||
        busy() ||
        !identical(before, state.entries)) {
      return null;
    }
    _apply(saved);
    return null;
  }

  void _apply(SavedChat chat) {
    final saved = chat.conversation;
    // Burada sunucuya ulasmamis bir mesaj varsa ekrandaki kalir.
    final unsent = state.entries.lastOrNull is UserEntry && !_waiting;
    if (saved == null) {
      // Biten sohbet (30 dk sessizlik, baska cihazda "+") ekrandan kalkar;
      // yazilmakta olan metin kalir. Bitmediyse sunucuda kaydi yoktur.
      if (chat.ended && !unsent) {
        if (state.entries.isNotEmpty) _clear(_empty(), keepDraft: true);
        return;
      }
      _expireIn(chat.expiresIn);
      return _giveUp();
    }
    var entries = savedEntries(saved);
    if (saved.id == _conversation) {
      entries = mergeEntries(entries, state.entries);
    } else {
      // Baska cihazda yeni sohbete gecilmis.
      if (unsent) return;
      stopReading();
      _conversation = saved.id;
    }
    final running = saved.messages.any((m) => m.state == SavedState.running);
    _stopWaiting();
    emit(state.copyWith(entries: entries, more: saved.more, sending: running));
    if (running) {
      _waiting = true;
      _poll = Timer(pollEvery, _ask);
    }
    _expireIn(chat.expiresIn);
  }

  /// Ekran acik beklerken de sohbet zamaninda kapansin. Sayac yalniz ne zaman
  /// sorulacagini belirler; kapanip kapanmadigini sunucu soyler.
  void _expireIn(Duration? left) {
    _idle?.cancel();
    _idle = left == null ? null : Timer(left, refresh);
  }

  /// Suren istegin sonucunu yeniden sorar.
  Future<void> _ask() async {
    final chat = _chat;
    final misses = _misses;
    final timer = _poll;
    final f = await _restore();
    // Islendi (gerekiyorsa yeni sayac kuruldu) ya da sohbet degisti.
    if (isClosed || chat != _chat || !_waiting || !identical(timer, _poll)) {
      return;
    }
    _misses = f == null ? misses : misses + 1;
    if (_misses > 10 ||
        f == AssistantFailure.disabled ||
        f == AssistantFailure.session) {
      return _giveUp();
    }
    _poll = Timer(pollEvery, _ask);
  }

  /// Sonuc ogrenilemedi: mesaj ayni `request_id` ile yeniden sorulabilir.
  void _giveUp() {
    if (!_waiting) return;
    _stopWaiting();
    final last = state.entries.lastOrNull;
    emit(state.copyWith(
        sending: false,
        entries: last is UserEntry && last.failure == null
            ? _replaceLast(
                UserEntry(last.request, failure: AssistantFailure.inProgress))
            : null));
  }

  void _stopWaiting() {
    _waiting = false;
    _misses = 0;
    _poll?.cancel();
    _poll = null;
  }

  // ---- Mesaj ----

  /// Yeni mesaj. Istek surerken ya da metin gecersizse false (gonderilmez);
  /// cift dokunma ikinci istek acmaz.
  bool send(String text,
      {bool voice = false,
      AssistantSelection? selection,
      AssistantDecision? decision}) {
    final message = text.trim();
    if (state.sending ||
        state.closing ||
        state.noticePending ||
        message.isEmpty ||
        message.length > kAssistantMessageMax) {
      return false;
    }
    stopReading();
    final entry = UserEntry(ChatRequest(
        requestId: _newId(),
        conversationId: _conversation,
        message: message,
        voice: voice,
        history: chatHistory(state.entries),
        selection: selection,
        decision: decision,
        seenConfirmation: seenConfirmation(state.entries)));
    _idle?.cancel();
    emit(state.copyWith(
        entries: [...state.entries, entry],
        sending: true,
        speechNotice: () => null));
    unawaited(_deliver(entry.request));
    return true;
  }

  /// Yanitlanamayan son mesaji AYNI istekle (ayni `request_id`) tekrar gonderir.
  void retry(String entryId) {
    final last = state.entries.lastOrNull;
    if (state.sending ||
        state.closing ||
        last is! UserEntry ||
        last.id != entryId ||
        last.failure?.retryable != true) {
      return;
    }
    emit(state.copyWith(
        entries: _replaceLast(UserEntry(last.request)), sending: true));
    unawaited(_deliver(last.request));
  }

  List<ChatEntry> _replaceLast(ChatEntry e) =>
      [...state.entries.take(state.entries.length - 1), e];

  Future<void> _deliver(ChatRequest request) async {
    final chat = _chat;
    ChatEntry? answer;
    AssistantFailure? failure;
    var changed = const <String, ConfirmStatus>{};
    ConversationInfo info;
    try {
      final reply = await _api.chat(request);
      answer = AssistantEntry('a-${request.requestId}', reply);
      changed = reply.confirmations;
      info = reply.conversation;
    } catch (e) {
      info = failureConversation(e);
      final cards = failureCards(e);
      if (cards.isNotEmpty) {
        answer = partialAnswer(request.requestId, cards);
      } else {
        failure = assistantFailureOf(e);
      }
    }
    if (isClosed || chat != _chat) return;
    if (failure == AssistantFailure.disabled) onDisabled?.call();
    // Onceki konusma bitmisti ve modele gitmedi: ekrandan da kalkar.
    final before = info.restarted
        ? const <ChatEntry>[]
        : withConfirmations(
            state.entries.sublist(0, state.entries.length - 1), changed);
    emit(state.copyWith(
        sending: false,
        more: info.restarted ? false : null,
        entries: [
          ...before,
          UserEntry(request, failure: failure),
          if (answer != null) answer,
        ]));
    _expireIn(info.expiresIn);
    // Istek sunucuya ulasmis, yaniti kaybolmus olabilir: gercek hali okunur
    // (yeni ozet cikmissa ekranda eskisi kalmasin).
    if (failure == AssistantFailure.network ||
        failure == AssistantFailure.inProgress) {
      unawaited(refresh());
    }
    if (answer is AssistantEntry && request.voice) read(answer.id);
  }

  // ---- Yaniti bildir ----

  /// Donen: hata; null = gonderildi. Hata bildirim penceresinde gosterilir.
  Future<AssistantFailure?> report(String requestId, AnswerReport r) async {
    final chat = _chat;
    try {
      await _api.report(requestId, r);
    } catch (e) {
      final f = assistantFailureOf(e);
      if (!isClosed && chat == _chat && f == AssistantFailure.disabled) {
        onDisabled?.call();
      }
      return f;
    }
    if (!isClosed && chat == _chat) {
      emit(state.copyWith(reports: {...state.reports, requestId: r}));
    }
    return null;
  }

  // ---- Geri al ----

  Future<void> undo(RecordCard card) async {
    if (!card.canCancel || card.cancelled || state.undoing.contains(card.id)) {
      return;
    }
    final chat = _chat;
    emit(state.copyWith(
        undoing: {...state.undoing, card.id},
        undoErrors: {...state.undoErrors}..remove(card.id)));
    String? error;
    try {
      await _api.undo(card);
    } catch (e) {
      error = apiErrorMessage(e);
    }
    if (isClosed || chat != _chat) return;
    emit(state.copyWith(
        undoing: {...state.undoing}..remove(card.id),
        undoErrors: {
          ...state.undoErrors,
          if (error != null) card.id: error,
        },
        entries: error != null ? null : _withCancelled(card.id)));
  }

  /// Onay kartinin dugmesi. API saklanan ozeti isler; model cagrilmaz.
  bool decide(ConfirmCard card, {required bool confirm}) =>
      card.status == ConfirmStatus.pending &&
      send(
          confirm
              ? l10nCurrent.assistantConfirmYes
              : l10nCurrent.commonCancelForm,
          decision: (id: card.id, confirm: confirm));

  /// Ayni kayit birden cok yanitta kart olabilir: hepsi guncellenir.
  List<ChatEntry> _withCancelled(String id) => mapCards(state.entries,
      (c) => c is RecordCard && c.id == id ? c.asCancelled() : c);

  // ---- Sesli okuma ----

  /// Ses yalniz sohbet ekrani acik ve mikrofon kapaliyken calar (ekrandan
  /// cikma, yeni kayit, arka plan). Kapaninca calan ses de durur.
  void allowAudio(bool allowed) {
    _audioAllowed = allowed;
    if (!allowed) stopReading();
  }

  Future<void> read(String entryId, {bool full = false}) async {
    if (!_audioAllowed || !state.speechAvailable) return;
    final entry = state.entries.where((e) => e.id == entryId).firstOrNull;
    if (entry is! AssistantEntry || !entry.readable) return;
    final a = entry.answer;
    final text = [if (full) a.speechFull, a.speech, a.reply]
        .firstWhere((t) => t.isNotEmpty);

    final run = ++_read;
    bool stale() => isClosed || run != _read;
    emit(state.copyWith(
        reading: () => (entryId: entryId, full: full, playing: false),
        speechNotice: () => null));
    try {
      await _audio.stop();
      for (final part in splitSpeech(text)) {
        final mp3 = await _api.speech(part);
        if (stale()) return;
        emit(state.copyWith(
            reading: () => (entryId: entryId, full: full, playing: true)));
        await _audio.play(mp3);
        if (stale()) return;
      }
      emit(state.copyWith(reading: () => null));
    } catch (e) {
      if (stale()) return;
      // Yapilandirilmamis ya da aylik sinir dolmus: dugmeler gizlenir.
      final status = e is DioException ? e.response?.statusCode : null;
      final off = status == 503 || status == 429;
      final l = l10nCurrent;
      emit(state.copyWith(
          reading: () => null,
          speechAvailable: off ? false : null,
          speechNotice: () => (
                entryId: entryId,
                text: off ? l.assistantReadUnavailable : l.assistantReadFailed
              )));
      // Kapanma gecici olabilir: guncel durum yeniden okunur.
      await loadStatus();
    }
  }

  void stopReading() {
    if (state.reading == null) return;
    _stopAudio();
    emit(state.copyWith(reading: () => null));
  }

  void _stopAudio() {
    _read++;
    unawaited(_audio.stop());
  }

  @override
  Future<void> close() {
    _idle?.cancel();
    _stopWaiting();
    _stopAudio();
    return super.close();
  }
}
