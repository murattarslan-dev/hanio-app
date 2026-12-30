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

/// Gecmisteki konusma satiri; secimle gonderilen mesajda [selection] da gider
/// (metin secenegin etiketiyle birebir aynidir).
typedef ChatTurn = ({bool user, String text, AssistantSelection? selection});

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
      this.selection});

  final String requestId;

  /// Sohbet basina bir kimlik ("+" ve kullanici degisimi yenisini baslatir).
  final String conversationId;
  final String message;
  final bool voice;
  final List<ChatTurn> history;
  final AssistantSelection? selection;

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
      };
}

class ChatReply {
  const ChatReply(
      {required this.reply,
      required this.speech,
      required this.speechFull,
      required this.cards});

  factory ChatReply.fromJson(Map<String, dynamic> j) => ChatReply(
        reply: '${j['reply'] ?? ''}'.trim(),
        speech: '${j['speech'] ?? ''}'.trim(),
        speechFull: '${j['speech_full'] ?? ''}'.trim(),
        cards: AssistantCard.parseAll(j['cards']),
      );

  final String reply;
  final String speech;
  final String speechFull;
  final List<AssistantCard> cards;
}

class AssistantRepository {
  // Getter: cubit uygulama boyunca yasar, istemci her cagrida sl'den okunur.
  Dio get _dio => sl<DioClient>().dio;

  /// Yalniz sohbet istegi uzun surebilir (~60 sn); diger uclar varsayilan kalir.
  static const chatTimeout = Duration(seconds: 90);

  Future<AssistantStatus> status() async {
    final resp = await _dio.get('/assistant/status');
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
