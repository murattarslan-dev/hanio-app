import 'dart:async';

import 'package:bloc/bloc.dart';
import 'package:dio/dio.dart';

import '../../../core/network/api_error.dart';
import '../../../l10n/l10n.dart';
import '../data/assistant_cards.dart';
import '../data/assistant_repository.dart';
import '../data/audio_output.dart';
import 'assistant_failure.dart';
import 'request_id.dart';
import 'speech_text.dart';

/// API siniri: mesaj 1..2000 karakter, gecmis en fazla 12 kayit.
const kAssistantMessageMax = 2000;
const kAssistantHistoryMax = 12;

sealed class ChatEntry {
  const ChatEntry(this.id);
  final String id;
}

class UserEntry extends ChatEntry {
  UserEntry(this.request, {this.failure}) : super(request.requestId);

  final ChatRequest request;
  final AssistantFailure? failure;
}

class AssistantEntry extends ChatEntry {
  const AssistantEntry(super.id, this.answer, {this.partial = false});

  final ChatReply answer;

  /// API yaniti tamamlayamadi (502 / yarida kesildi) ama kartlardaki kayitlar olustu.
  final bool partial;

  /// Okunacak metin var mi ("Sesli oku" yalniz o zaman).
  bool get readable =>
      !partial && (answer.speech.isNotEmpty || answer.reply.isNotEmpty);
}

/// Sesli okunan yanit; [playing] degilse ses hazirlaniyor.
typedef Reading = ({String entryId, bool full, bool playing});

class AssistantState {
  const AssistantState(
      {this.entries = const [],
      this.sending = false,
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
      this.undoErrors = const {}});

  final List<ChatEntry> entries;
  final bool sending;

  /// Durum bu kullanici icin en az bir kez okundu. Okunana kadar bilgilendirme
  /// gerekip gerekmedigi bilinmez, mesaj alani acilmaz.
  final bool ready;

  /// Ilk durum okunamadi ([ready] degilken "Tekrar dene").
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

  AssistantState copyWith(
          {List<ChatEntry>? entries,
          bool? sending,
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
          Map<String, String>? undoErrors}) =>
      AssistantState(
          entries: entries ?? this.entries,
          sending: sending ?? this.sending,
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
          undoErrors: undoErrors ?? this.undoErrors);
}

/// Asistan sohbeti. Uygulama boyunca tek ornek (main.dart): baska ekrana gidip
/// donunce sohbet durur. Yalniz bellektedir; cikista ve kullanici / sirket
/// degisiminde [bindUser] ile silinir.
class AssistantCubit extends Cubit<AssistantState> {
  AssistantCubit(this._api, this._audio,
      {String Function()? newId, String Function()? newConversationId})
      : _newId = newId ?? newRequestId,
        _newConversationId = newConversationId ?? newRequestId,
        super(const AssistantState());

  final AssistantRepository _api;
  final AudioOutput _audio;
  final String Function() _newId;
  final String Function() _newConversationId;

  /// API asistani kapali bulunca (403): kabuktaki bayrak yenilensin.
  void Function()? onDisabled;

  String? _user;
  bool _entered = false;

  // Durum istegi sirasi: kullanici degisince ve kabulden sonra eski yanit yazilmaz.
  int _status = 0;

  /// Sohbetin kimligi (`conversation_id`); [_clear] yenisini baslatir.
  late String _conversation = _newConversationId();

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

  void newChat() {
    if (state.sending) return;
    _clear(AssistantState(
        ready: state.ready,
        statusFailure: state.statusFailure,
        notice: state.notice,
        accepting: state.accepting,
        noticeFailure: state.noticeFailure,
        available: state.available,
        speechAvailable: state.speechAvailable));
  }

  void _clear(AssistantState next) {
    _chat++;
    _conversation = _newConversationId();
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
      final old = e is DioException && e.response?.statusCode == 404;
      if (!state.ready && !old) {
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
      _status++;
      emit(state.copyWith(
          accepting: false,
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

  // ---- Mesaj ----

  /// Yeni mesaj. Istek surerken ya da metin gecersizse false (gonderilmez);
  /// cift dokunma ikinci istek acmaz.
  bool send(String text, {bool voice = false, AssistantSelection? selection}) {
    final message = text.trim();
    if (state.sending ||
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
        history: _history(),
        selection: selection));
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
    try {
      answer =
          AssistantEntry('a-${request.requestId}', await _api.chat(request));
    } catch (e) {
      final cards = failureCards(e);
      if (cards.isNotEmpty) {
        answer = AssistantEntry(
            'a-${request.requestId}',
            ChatReply(
                reply: l10nCurrent.assistantPartialFailure,
                speech: '',
                speechFull: '',
                cards: cards),
            partial: true);
      } else {
        failure = assistantFailureOf(e);
      }
    }
    if (isClosed || chat != _chat) return;
    if (failure == AssistantFailure.disabled) onDisabled?.call();
    emit(state.copyWith(
        sending: false,
        entries: answer != null
            ? [...state.entries, answer]
            : _replaceLast(UserEntry(request, failure: failure))));
    if (answer is AssistantEntry && request.voice) read(answer.id);
  }

  /// Onceki konusma, duz metin. Yanitlanmamis mesajlar gitmez; olusan ya da
  /// sonradan geri alinan kayitlarin kodu eklenir (asistan bilsin).
  List<ChatTurn> _history() {
    final l = l10nCurrent;
    final out = <ChatTurn>[];
    for (final e in state.entries) {
      switch (e) {
        case UserEntry(:final request, failure: null):
          out.add((
            user: true,
            text: request.message,
            selection: request.selection
          ));
        case UserEntry():
          break;
        case AssistantEntry(:final answer, :final partial):
          final records = answer.cards.whereType<RecordCard>();
          final undone =
              records.where((c) => c.cancelled).map((c) => c.code).join(', ');
          final text = [
            answer.reply,
            if (partial)
              l.assistantHistoryRecords(records.map((c) => c.code).join(', ')),
            if (undone.isNotEmpty) l.assistantHistoryUndone(undone),
          ].where((t) => t.isNotEmpty).join('\n');
          if (text.isNotEmpty) {
            out.add((user: false, text: text, selection: null));
          }
      }
    }
    return out.length <= kAssistantHistoryMax
        ? out
        : out.sublist(out.length - kAssistantHistoryMax);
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

  /// Ayni kayit birden cok yanitta kart olabilir: hepsi guncellenir.
  List<ChatEntry> _withCancelled(String id) => [
        for (final e in state.entries)
          if (e is AssistantEntry)
            AssistantEntry(
                e.id,
                ChatReply(
                    reply: e.answer.reply,
                    speech: e.answer.speech,
                    speechFull: e.answer.speechFull,
                    cards: [
                      for (final c in e.answer.cards)
                        c is RecordCard && c.id == id ? c.asCancelled() : c,
                    ]),
                partial: e.partial)
          else
            e,
      ];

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
    _stopAudio();
    return super.close();
  }
}
