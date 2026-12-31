import 'dart:async';
import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:hanio_app/core/di/locator.dart';
import 'package:hanio_app/core/network/dio_client.dart';
import 'package:hanio_app/core/storage/token_storage.dart';
import 'package:hanio_app/features/assistant/data/audio_output.dart';
import 'package:hanio_app/features/assistant/data/speech_input.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Sozlesmedeki (`/assistant/*`) uclari taklit eden HTTP katmani. Sohbet
/// istekleri sirayla [chat] kuyrugundan yanitlanir.
class FakeAssistantApi implements HttpClientAdapter {
  final requests = <RequestOptions>[];
  final chat = <FutureOr<ResponseBody> Function(RequestOptions o)>[];
  final other = <String, FutureOr<ResponseBody> Function(RequestOptions o)>{};
  bool speechAvailable = true;

  /// `/assistant/status` → `notice`; null = eski API (alan yok).
  Map<String, dynamic>? notice;

  /// `/assistant/conversation`: acik sohbet (null = yok), [ended] ekrandaki
  /// sohbet bitti. [conversations] false: eski API, uclar yok (404).
  Map<String, dynamic>? saved;
  bool ended = false;
  bool conversations = true;

  /// `/assistant/reports`; false: eski API (404).
  bool reports = true;

  List<Map<String, dynamic>> bodies(String path) => [
        for (final r in requests)
          if (r.path == path) Map<String, dynamic>.from(r.data as Map),
      ];

  @override
  Future<ResponseBody> fetch(RequestOptions o, Stream<Uint8List>? requestStream,
      Future<void>? cancelFuture) async {
    requests.add(o);
    final custom = other['${o.method} ${o.path}'];
    if (custom != null) return custom(o);
    switch (o.path) {
      case '/assistant/status':
        return ok({
          'available': true,
          'speech_available': speechAvailable,
          if (notice != null) 'notice': {...?notice},
        });
      case '/assistant/notice':
        notice = {...?notice, 'accepted': true};
        return ok({'notice': notice!});
      case '/assistant/conversation' when conversations:
        return ok({'conversation': saved, 'ended': ended, 'expires_in': null});
      case '/assistant/conversation/close' when conversations:
        return ok({'closed': true});
      case '/assistant/reports' when reports:
        return ok({'reported': true});
      case '/assistant/chat':
        if (chat.isNotEmpty) return chat.removeAt(0)(o);
      case '/assistant/speech':
        return ResponseBody.fromBytes(utf8.encode('mp3:${o.data['text']}'), 200,
            headers: {
              Headers.contentTypeHeader: ['audio/mpeg'],
            });
    }
    return apiFail(404, 'not_found');
  }

  @override
  void close({bool force = false}) {}
}

Map<String, dynamic> noticeJson(
        {int version = 1, bool accepted = false, int? days = 180}) =>
    {
      'version': version,
      'accepted': accepted,
      if (days != null) 'retention_days': days,
    };

ResponseBody ok(Object data) => _json({'success': true, 'data': data}, 200);

ResponseBody apiFail(int status, String code,
        [Map<String, dynamic>? details]) =>
    _json({
      'success': false,
      'error': {
        'code': code,
        'message': 'sunucu mesaji',
        if (details != null) 'details': details,
      }
    }, status);

ResponseBody _json(Object body, int status) =>
    ResponseBody.fromString(jsonEncode(body), status, headers: {
      Headers.contentTypeHeader: [Headers.jsonContentType],
    });

Never offline(RequestOptions o) =>
    throw DioException.connectionError(requestOptions: o, reason: 'ag yok');

ResponseBody reply(
        {String text = 'Tamam.',
        String speech = 'Tamam.',
        String full = '',
        List<Map<String, dynamic>> cards = const [],
        String? awaiting,
        List<Map<String, dynamic>> confirmations = const [],
        bool restarted = false,
        int? expiresIn}) =>
    ok({
      'request_id': 'x',
      'reply': text,
      'speech': speech,
      'speech_full': full,
      'cards': cards,
      'awaiting': awaiting,
      'confirmations': confirmations,
      'conversation': {'restarted': restarted, 'expires_in': expiresIn},
    });

Map<String, dynamic> savedJson(List<Map<String, dynamic>> messages,
        {bool more = false}) =>
    {'id': 'sunucu-1', 'more': more, 'messages': messages};

Map<String, dynamic> savedMessage(String id, String message,
        {String state = 'done',
        String reply = '',
        String? awaiting,
        String? error,
        Map<String, dynamic>? confirmation,
        List<Map<String, dynamic>> cards = const []}) =>
    {
      'request_id': id,
      'created_at': '2026-12-30T08:00:00Z',
      'source': 'text',
      'message': message,
      'selection': null,
      'confirmation': confirmation,
      'state': state,
      'reply': reply,
      'speech': reply,
      'speech_full': reply,
      'cards': cards,
      'awaiting': awaiting,
      'error_code': error,
    };

/// `sl`'yi sahte API ile kurar.
Future<FakeAssistantApi> setupFakeApi(
    {String access = 'eski', String refresh = 'yenileme'}) async {
  SharedPreferences.setMockInitialValues({});
  await sl.reset();
  final api = FakeAssistantApi();
  final storage = TokenStorage(secureEnabled: false);
  await storage.save(access: access, refresh: refresh);
  final client = DioClient(storage);
  client.dio.httpClientAdapter = api;
  client.public.httpClientAdapter = api;
  sl.registerSingleton<TokenStorage>(storage);
  sl.registerSingleton<DioClient>(client);
  return api;
}

class FakeAudio implements AudioOutput {
  final played = <String>[];
  Object? error;

  /// Calan sesin tamamlayicisi; [finish] sesi bitirir.
  Completer<void>? _done;
  bool get playing => _done != null;

  @override
  Future<void> play(Uint8List mp3) async {
    if (error != null) throw error!;
    played.add(utf8.decode(mp3));
    await (_done = Completer<void>()).future;
  }

  void finish() {
    _done?.complete();
    _done = null;
  }

  @override
  Future<void> stop() async => finish();
}

class FakeSpeech implements SpeechInput {
  FakeSpeech({this.isSupported = true});
  final bool isSupported;
  int starts = 0;
  int cancels = 0;
  late ValueChanged<String> onText;
  late VoidCallback onEnd;
  late ValueChanged<SpeechIssue> onIssue;

  @override
  Future<bool> supported() async => isSupported;

  @override
  Future<void> start(
      {required ValueChanged<String> onText,
      required VoidCallback onEnd,
      required ValueChanged<SpeechIssue> onIssue}) async {
    starts++;
    this.onText = onText;
    this.onEnd = onEnd;
    this.onIssue = onIssue;
  }

  @override
  Future<void> cancel() async => cancels++;
}

// ---- Sozlesmedeki ornek kartlar ----

Map<String, dynamic> paymentJson(
        {String id = 'p1', bool canCancel = true, String? name}) =>
    {
      'type': 'payment',
      'id': id,
      'code': 'THS-0148',
      'status': 'cleared',
      'customer_id': 'c1',
      'customer_name': name ?? 'Yılmaz Ticaret',
      'amount': 5000,
      'currency': 'TRY',
      'method': 'cash',
      'account_name': 'Merkez kasa',
      'date': '2026-12-29',
      'customer_balance': 12500.0,
      'can_cancel': canCancel,
    };

Map<String, dynamic> quoteJson({String? name}) => {
      'type': 'quote',
      'id': 'o1',
      'code': 'ORD-0212',
      'status': 'draft',
      'customer_id': 'c2',
      'customer_name': name ?? 'Kaya Medikal',
      'subtotal': 11000,
      'tax_total': 2200,
      'grand_total': 13200,
      'currency': 'TRY',
      'items': [
        {'name': 'Eldiven', 'quantity': 100, 'unit_price': 90, 'total': 9000},
        {'name': 'Maske', 'quantity': 20, 'unit_price': 100, 'total': 2000},
      ],
      'installments': [
        for (final m in ['01', '02', '03'])
          {'due_date': '2027-$m-29', 'amount': 4400},
      ],
      'can_cancel': true,
    };

Map<String, dynamic> choiceJson({String? name}) => {
      'type': 'choice',
      'kind': 'customer',
      'title': 'Hangi müşteri?',
      'options': [
        {
          'id': 'c1',
          'label': name ?? 'Yılmaz Ticaret',
          'detail': 'Borcu 17.500,00 TRY',
          'badge': 'Gecikmiş'
        },
        {
          'id': 'c3',
          'label': 'Yılmaz İnşaat',
          'detail': 'Borcu 3.200,00 TRY',
          'badge': null
        },
        {
          'id': 'c4',
          'label': 'Ahmet Yılmaz',
          'detail': 'Açık borcu yok',
          'badge': null
        },
      ],
    };

Map<String, dynamic> customerJson({String? name}) => {
      'type': 'customer',
      'id': 'c5',
      'name': name ?? 'Demir Yapı',
      'balance': 36000,
      'currency': 'TRY',
      'overdue_amount': 12000,
    };

Map<String, dynamic> listJson({String? name}) => {
      'type': 'list',
      'kind': 'calendar',
      'title': 'Bugün',
      'rows': [
        {
          'title': name ?? 'Yılmaz Ticaret ziyareti',
          'detail': 'Planlı ziyaret',
          'value': '14:00',
          'target': {'type': 'visit', 'id': 'v1'}
        },
        {
          'title': 'Demir Yapı taksiti',
          'detail': null,
          'value': '12.000,00 TRY',
          'target': {'type': 'order', 'id': 'o9'}
        },
        {'title': 'Not', 'detail': null, 'value': null, 'target': null},
      ],
      'more': true,
    };

Map<String, dynamic> confirmJson(
        {String id = 'k1',
        String status = 'pending',
        String action = 'payment',
        String? contact = 'Murat Arslan',
        Map<String, dynamic>? record}) =>
    {
      'type': 'confirm',
      'id': id,
      'action': action,
      'status': status,
      'intro': 'Murat Arslan, Marsoft firmasının bağlantısı; tahsilat bu '
          'firmaya kaydedilecek. Onaylıyor musun?',
      'contact_name': contact,
      'note': null,
      'record': record ??
          {
            ...paymentJson(name: 'Marsoft', canCancel: false),
            'id': '00000000-0000-0000-0000-000000000000',
            'code': '',
            'amount': 1000,
            'customer_balance': null,
          },
      'effects': <String>[],
    };
