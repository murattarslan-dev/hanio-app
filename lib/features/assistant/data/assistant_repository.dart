import 'dart:async';
import 'dart:typed_data';

import 'package:dio/dio.dart';

import '../../../core/di/locator.dart';
import '../../../core/network/dio_client.dart';
import '../../orders/orders_module.dart' show cancelDraftQuote;
import '../../payments/payments_module.dart' show cancelPaymentRecord;
import 'assistant_cards.dart';

/// Kullanicinin secim kartinda dokundugu secenek.
typedef AssistantSelection = ({String type, String id, String label});

Map<String, String> _selectionJson(AssistantSelection s) =>
    {'type': s.type, 'id': s.id, 'label': s.label};

/// Onay kartinda dokunulan dugme.
typedef AssistantDecision = ({String id, bool confirm});

/// Gecmisteki konusma satiri; secimle gonderilen mesajda [selection] da gider
/// (metin secenegin etiketiyle birebir aynidir).
typedef ChatTurn = ({bool user, String text, AssistantSelection? selection});

/// Bu surumun metnini gosterebildigi bilgilendirme (API `noticeVersion`). API
/// daha yenisini isterse bilgilendirme donmez: sohbet calisir, saklanmaz.
/// Metnin anlami degisince API ile birlikte artir.
const kAssistantNoticeVersion = 2;

/// Sohbetlerin saklandigina dair bilgilendirme (`/assistant/status` → `notice`).
/// Kabul sunucudadir; cihazda isaret tutulmaz. [retentionDays] 0 = sure bilinmiyor.
typedef AssistantNotice = ({int version, bool accepted, int retentionDays});

typedef AssistantStatus = ({
  bool available,
  bool speechAvailable,

  /// null: eski API, bilgilendirme yok.
  AssistantNotice? notice,
});

AssistantNotice? _noticeOf(Object? j) {
  if (j is! Map || j['version'] is! int) return null;
  final days = j['retention_days'];
  return (
    version: j['version'] as int,
    accepted: j['accepted'] == true,
    retentionDays: days is int && days > 0 ? days : 0
  );
}

/// Bir kullanici mesajinin istegi. Tekrar gonderimde AYNI nesne kullanilir:
/// `request_id` degismedigi icin API ikinci kez islemez.
class ChatRequest {
  const ChatRequest(
      {required this.requestId,
      required this.conversationId,
      required this.message,
      required this.voice,
      required this.history,
      this.selection,
      this.decision,
      this.seenConfirmation});

  final String requestId;

  /// Sohbet basina bir kimlik ("+" ve kullanici degisimi yenisini baslatir).
  final String conversationId;
  final String message;
  final bool voice;
  final List<ChatTurn> history;
  final AssistantSelection? selection;
  final AssistantDecision? decision;

  /// Gonderilirken ekrandaki SON yanitin onay karti; yoksa null. API yazili
  /// "tamam"i yalniz bu karta uygular: gorulmeyen ozet onaylanamaz.
  final String? seenConfirmation;

  Map<String, dynamic> toJson() => {
        'request_id': requestId,
        'conversation_id': conversationId,
        'message': message,
        'source': voice ? 'voice' : 'text',
        'history': [
          for (final h in history)
            {
              'role': h.user ? 'user' : 'assistant',
              'text': h.text,
              if (h.selection case final s?) 'selection': _selectionJson(s),
            },
        ],
        if (selection case final s?) 'selection': _selectionJson(s),
        'seen_confirmation': seenConfirmation,
        if (decision case final d?)
          'confirmation': {
            'id': d.id,
            'decision': d.confirm ? 'confirm' : 'cancel',
          },
      };
}

/// Yanit ya da hatayla gelen sohbet durumu. [restarted]: onceki konusma
/// bitmisti (30 dk sessizlik), bu mesaj yenisini acti. [expiresIn]: sohbetin
/// kapanmasina kalan sure; null = islemiyor (yarim is ya da eski API).
typedef ConversationInfo = ({bool restarted, Duration? expiresIn});

ConversationInfo conversationInfoOf(Object? j) => (
      restarted: j is Map && j['restarted'] == true,
      expiresIn: _seconds(j is Map ? j['expires_in'] : null)
    );

Duration? _seconds(Object? v) => v is int ? Duration(seconds: v) : null;

/// "Yaniti bildir" nedeni; ad API'ye oldugu gibi gider.
enum ReportReason { wrong, offensive, other }

/// API siniri: bildirim notu.
const kAssistantReportNoteMax = 500;

typedef AnswerReport = ({ReportReason reason, String note});

/// Yanitin bekledigi cevap (API `awaiting`).
enum Awaiting { choice, question, confirm }

class ChatReply {
  const ChatReply(
      {required this.reply,
      required this.speech,
      required this.speechFull,
      required this.cards,
      this.awaiting,
      this.confirmations = const {},
      this.conversation = (restarted: false, expiresIn: null)});

  factory ChatReply.fromJson(Map<String, dynamic> j) {
    final cards = AssistantCard.parseAll(j['cards']);
    return ChatReply(
      reply: '${j['reply'] ?? ''}'.trim(),
      speech: '${j['speech'] ?? ''}'.trim(),
      speechFull: '${j['speech_full'] ?? ''}'.trim(),
      cards: cards,
      // Alan yoksa (eski API) yalniz secim karti kesin bilgidir.
      awaiting: j.containsKey('awaiting')
          ? Awaiting.values.asNameMap()[j['awaiting']]
          : cards.any((c) => c is ChoiceCard)
              ? Awaiting.choice
              : null,
      confirmations: {
        for (final c in j['confirmations'] is List
            ? j['confirmations'] as List
            : const [])
          if (c is Map) '${c['id']}': confirmStatusOf(c['status']),
      },
      conversation: conversationInfoOf(j['conversation']),
    );
  }

  final String reply;
  final String speech;
  final String speechFull;
  final List<AssistantCard> cards;

  /// Asistan isi bitirmek icin cevap bekliyor; null = is bitti.
  final Awaiting? awaiting;

  /// Bu istekte durumu degisen onay kartlari (kart kimligi → durum).
  final Map<String, ConfirmStatus> confirmations;
  final ConversationInfo conversation;

  ChatReply withCards(List<AssistantCard> cards) => ChatReply(
      reply: reply,
      speech: speech,
      speechFull: speechFull,
      cards: cards,
      awaiting: awaiting);
}

/// Mesajin sunucudaki durumu. [partial]: yarida kaldi, kayit yazilmis olabilir;
/// yeniden gonderilmez.
enum SavedState { running, done, failed, partial }

/// Sunucuda duran sohbetin bir mesaji ve yaniti.
class SavedMessage {
  const SavedMessage(
      {required this.requestId,
      required this.message,
      required this.voice,
      required this.selection,
      required this.decision,
      required this.state,
      required this.answer,
      required this.errorCode});

  factory SavedMessage.fromJson(Map<String, dynamic> j) {
    final s = j['selection'];
    final d = j['confirmation'];
    return SavedMessage(
      requestId: '${j['request_id']}',
      message: '${j['message'] ?? ''}',
      voice: j['source'] == 'voice',
      selection: s is Map
          ? (type: '${s['type']}', id: '${s['id']}', label: '${s['label']}')
          : null,
      decision: d is Map
          ? (id: '${d['id']}', confirm: d['decision'] == 'confirm')
          : null,
      // Taninmayan durum: guvenli taraf, yeniden gonderilmez.
      state: SavedState.values.asNameMap()[j['state']] ?? SavedState.partial,
      answer: ChatReply.fromJson(j),
      errorCode: j['error_code'] as String?,
    );
  }

  final String requestId;
  final String message;
  final bool voice;
  final AssistantSelection? selection;
  final AssistantDecision? decision;
  final SavedState state;
  final ChatReply answer;
  final String? errorCode;
}

/// [more]: daha eski mesajlar var, gonderilmedi.
typedef SavedConversation = ({
  String id,
  bool more,
  List<SavedMessage> messages
});

/// [ended]: ekrandaki sohbet bitti (baska cihazda kapatildi ya da 30 dk sessiz
/// kaldi). Karar sunucunundur; cihaz saatine bakilmaz.
typedef SavedChat = ({
  SavedConversation? conversation,
  bool ended,
  Duration? expiresIn
});

class AssistantRepository {
  // Getter: cubit uygulama boyunca yasar, istemci her cagrida sl'den okunur.
  Dio get _dio => sl<DioClient>().dio;

  /// Yalniz sohbet istegi uzun surebilir (~60 sn); diger uclar varsayilan kalir.
  static const chatTimeout = Duration(seconds: 90);

  Future<AssistantStatus> status() async {
    final resp = await _dio.get('/assistant/status',
        queryParameters: {'notice': kAssistantNoticeVersion});
    final d = resp.data['data'] as Map;
    return (
      available: d['available'] == true,
      speechAvailable: d['speech_available'] == true,
      notice: _noticeOf(d['notice'])
    );
  }

  /// Kullanici [version] surumlu bilgilendirmeyi okudu. Tekrar cagri zararsiz.
  Future<void> acceptNotice(int version) =>
      _dio.post('/assistant/notice', data: {'version': version});

  /// Kullanicinin sunucudaki acik sohbeti; [current] ekrandaki sohbettir.
  Future<SavedChat> conversation(String current) async {
    final resp = await _dio
        .get('/assistant/conversation', queryParameters: {'current': current});
    final d = resp.data['data'] as Map;
    final c = d['conversation'];
    return (
      ended: d['ended'] == true,
      expiresIn: _seconds(d['expires_in']),
      conversation: c is! Map
          ? null
          : (
              id: '${c['id']}',
              more: c['more'] == true,
              messages: [
                for (final m in c['messages'] as List)
                  SavedMessage.fromJson(Map<String, dynamic>.from(m as Map)),
              ]
            )
    );
  }

  /// Sohbet bitti: sunucu isaretler, bir daha geri acmaz (kayit silinmez).
  Future<void> closeConversation(String id) =>
      _dio.post('/assistant/conversation/close', data: {'conversation_id': id});

  Future<ChatReply> chat(ChatRequest r) async {
    // Web'de tarayici istemcisi yanit basligi gelene kadar connectTimeout
    // sayar; ikisi de uzatilir, toplam sureyi [timer] sinirlar.
    final token = CancelToken();
    final timer = Timer(chatTimeout, token.cancel);
    try {
      final resp = await _dio.post('/assistant/chat',
          data: r.toJson(),
          cancelToken: token,
          options: Options(
              connectTimeout: chatTimeout, receiveTimeout: chatTimeout));
      return ChatReply.fromJson(
          Map<String, dynamic>.from(resp.data['data'] as Map));
    } finally {
      timer.cancel();
    }
  }

  /// Kullanici [requestId] yanitini bildirdi. Metni API kendi kaydindan alir;
  /// tekrar cagri ayni bildirimi gunceller.
  Future<void> report(String requestId, AnswerReport r) =>
      _dio.post('/assistant/reports', data: {
        'request_id': requestId,
        'reason': r.reason.name,
        if (r.note.isNotEmpty) 'note': r.note,
      });

  /// Metnin mp3 sesi (bellekte; diske yazilmaz).
  Future<Uint8List> speech(String text) async {
    final resp = await _dio.post<List<int>>('/assistant/speech',
        data: {'text': text},
        options: Options(responseType: ResponseType.bytes));
    return Uint8List.fromList(resp.data ?? const []);
  }

  /// "Geri al": mevcut iptal uclari (asistana ozel uc yok).
  Future<void> undo(RecordCard card) => switch (card) {
        PaymentCard() => cancelPaymentRecord(card.id),
        QuoteCard() => cancelDraftQuote(card.id),
      };
}
