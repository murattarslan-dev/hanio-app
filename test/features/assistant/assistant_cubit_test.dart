import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hanio_app/core/di/locator.dart';
import 'package:hanio_app/core/network/dio_client.dart';
import 'package:hanio_app/features/assistant/data/assistant_cards.dart';
import 'package:hanio_app/features/assistant/data/assistant_repository.dart';
import 'package:hanio_app/features/assistant/data/speech_input.dart';
import 'package:hanio_app/features/assistant/logic/assistant_cubit.dart';
import 'package:hanio_app/features/assistant/logic/assistant_failure.dart';
import 'package:hanio_app/features/assistant/logic/dictation_cubit.dart';

import 'support.dart';

const _chat = '/assistant/chat';
const _speech = '/assistant/speech';

void main() {
  late FakeAssistantApi api;
  late FakeAudio audio;
  late AssistantCubit cubit;

  setUp(() async {
    api = await setupFakeApi();
    audio = FakeAudio();
    var n = 0;
    cubit =
        AssistantCubit(AssistantRepository(), audio, newId: () => 'id-${++n}')
          ..bindUser('co1/u1')
          ..allowAudio(true);
    await cubit.loadStatus();
  });
  tearDown(() => cubit.close());

  Future<void> settle() async {
    for (var i = 0; i < 20; i++) {
      await pumpEventQueue();
    }
  }

  UserEntry lastUser() => cubit.state.entries.last as UserEntry;
  AssistantEntry lastAnswer() => cubit.state.entries.last as AssistantEntry;

  group('mesaj', () {
    test('sozlesme govdesi ve 90 sn yalniz bu istekte', () async {
      api.chat.add((_) => reply(text: 'Girdim.', cards: [paymentJson()]));
      expect(cubit.send(' Tahsilat gir '), isTrue);
      expect(cubit.state.sending, isTrue);
      await settle();
      expect(api.bodies(_chat).single, {
        'request_id': 'id-1',
        'message': 'Tahsilat gir',
        'source': 'text',
        'history': <Object>[],
      });
      final opts = api.requests.last;
      expect(opts.receiveTimeout, const Duration(seconds: 90));
      expect(sl<DioClient>().dio.options.receiveTimeout,
          const Duration(seconds: 20));
      expect(cubit.state.sending, isFalse);
      expect(lastAnswer().answer.cards.single, isA<PaymentCard>());
    });

    test('cift dokunma ikinci istek acmaz', () async {
      final gate = Completer<ResponseBody>();
      api.chat.add((_) => gate.future);
      expect(cubit.send('a'), isTrue);
      expect(cubit.send('a'), isFalse);
      gate.complete(reply());
      await settle();
      expect(api.bodies(_chat), hasLength(1));
    });

    test('bos ve cok uzun metin gonderilmez', () {
      expect(cubit.send('  '), isFalse);
      expect(cubit.send('a' * 2001), isFalse);
      expect(cubit.state.entries, isEmpty);
    });

    test('gecmis: son 12 kayit, yanitlanmayan mesaj yok', () async {
      for (var i = 0; i < 7; i++) {
        api.chat.add((_) => reply(text: 'y$i'));
        cubit.send('m$i');
        await settle();
      }
      api.chat.add((_) => apiFail(400, 'validation'));
      cubit.send('bozuk');
      await settle();
      api.chat.add((_) => reply());
      cubit.send('son');
      await settle();
      final h = api.bodies(_chat).last['history'] as List;
      expect(h, hasLength(12));
      expect(h.first, {'role': 'user', 'text': 'm1'});
      expect(h.last, {'role': 'assistant', 'text': 'y6'});
    });

    test('secim: etiket mesaj olur, selection gider', () async {
      api.chat.add((_) => reply());
      cubit.send('Yılmaz Ticaret',
          selection: (type: 'customer', id: 'c1', label: 'Yılmaz Ticaret'));
      await settle();
      final b = api.bodies(_chat).single;
      expect(b['message'], 'Yılmaz Ticaret');
      expect(b['selection'],
          {'type': 'customer', 'id': 'c1', 'label': 'Yılmaz Ticaret'});
      // Sonraki mesajin gecmisinde secim de durur.
      api.chat.add((_) => reply());
      cubit.send('devam');
      await settle();
      expect((api.bodies(_chat).last['history'] as List).first, {
        'role': 'user',
        'text': 'Yılmaz Ticaret',
        'selection': b['selection'],
      });
    });
  });

  group('tekrar deneme', () {
    test('ag hatasinda ayni govde ve ayni request_id', () async {
      api.chat
        ..add(offline)
        ..add((_) => reply());
      cubit.send('Tahsilat gir', voice: true);
      await settle();
      expect(lastUser().failure, AssistantFailure.network);
      cubit.retry('id-1');
      cubit.retry('id-1');
      await settle();
      final b = api.bodies(_chat);
      expect(b, hasLength(2));
      expect(b[0], b[1]);
      expect(b[0]['request_id'], 'id-1');
      expect(cubit.state.entries, hasLength(2));
    });

    test('401: token yenilenir, ayni request_id bir kez daha gider', () async {
      api.chat
        ..add((_) => apiFail(401, 'unauthorized'))
        ..add((_) => reply(text: 'Oldu.'));
      api.other['POST /auth/refresh'] =
          (_) => ok({'access_token': 'yeni', 'refresh_token': 'r2'});
      cubit.send('Tahsilat gir');
      await settle();
      final b = api.bodies(_chat);
      expect(b.map((e) => e['request_id']), ['id-1', 'id-1']);
      expect(api.requests.last.headers['Authorization'], 'Bearer yeni');
      expect(lastAnswer().answer.reply, 'Oldu.');
    });

    test('401 sonrasi ikinci denemenin KENDI hatasi gorunur', () async {
      api.other['POST /auth/refresh'] =
          (_) => ok({'access_token': 'yeni', 'refresh_token': 'r2'});
      api.chat
        ..add((_) => apiFail(401, 'unauthorized'))
        ..add(offline)
        ..add((_) => reply());
      cubit.send('Tahsilat gir');
      await settle();
      expect(lastUser().failure, AssistantFailure.network);
      cubit.retry('id-1');
      await settle();
      expect(api.bodies(_chat).map((e) => e['request_id']).toSet(), {'id-1'});
    });

    test('sozlesmedeki hata kodlari', () async {
      const cases = [
        (409, 'request_in_progress', AssistantFailure.inProgress, true),
        (409, 'request_interrupted', AssistantFailure.interrupted, false),
        (503, 'assistant_unavailable', AssistantFailure.unavailable, true),
        (429, 'rate_limited', AssistantFailure.rateLimited, true),
        (429, 'monthly_limit', AssistantFailure.monthlyLimit, false),
        (403, 'assistant_disabled', AssistantFailure.disabled, false),
        (400, 'bad_request', AssistantFailure.invalid, false),
        (502, 'assistant_failed', AssistantFailure.failed, true),
        (500, 'internal', AssistantFailure.failed, true),
        (404, 'not_found', AssistantFailure.unavailable, true),
      ];
      var disabled = 0;
      cubit.onDisabled = () => disabled++;
      for (final (status, code, want, retryable) in cases) {
        cubit.newChat();
        api.chat.clear();
        api.requests.clear();
        api.chat.add((_) => apiFail(status, code));
        cubit.send('x');
        await settle();
        expect(lastUser().failure, want, reason: code);
        api.chat.add((_) => reply());
        cubit.retry(lastUser().id);
        await settle();
        expect(api.bodies(_chat), hasLength(retryable ? 2 : 1), reason: code);
      }
      expect(disabled, 1);
    });

    test('yarida kesilen istekte olusan kayitlar da gosterilir', () async {
      api.chat.add((_) => apiFail(409, 'request_interrupted', {
            'cards': [paymentJson()]
          }));
      cubit.send('Tahsilat gir');
      await settle();
      expect(lastAnswer().partial, isTrue);
      expect(lastAnswer().answer.cards.single, isA<PaymentCard>());
    });

    test('502 ile gelen kartlar gosterilir, istek tekrarlanmaz', () async {
      api.chat.add((_) => apiFail(502, 'assistant_failed', {
            'cards': [paymentJson()]
          }));
      cubit.send('Tahsilat gir', voice: true);
      await settle();
      expect(lastAnswer().partial, isTrue);
      expect(lastAnswer().answer.cards, hasLength(1));
      expect(audio.played, isEmpty);
      api.chat.add((_) => reply());
      cubit.send('devam');
      await settle();
      expect((api.bodies(_chat).last['history'] as List).last['text'],
          contains('THS-0148'));
    });
  });

  group('geri al', () {
    test('tahsilat: mevcut iptal ucu, kilit, iptal gorunumu', () async {
      api.chat.add((_) => reply(cards: [paymentJson()]));
      cubit.send('Tahsilat gir');
      await settle();
      final gate = Completer<ResponseBody>();
      api.other['POST /payments/p1/cancel'] = (_) => gate.future;
      final card = lastAnswer().answer.cards.single as PaymentCard;
      cubit.undo(card);
      cubit.undo(card);
      await settle();
      expect(cubit.state.undoing, {'p1'});
      gate.complete(ok({'id': 'p1', 'status': 'cancelled'}));
      await settle();
      expect(api.requests.where((r) => r.path == '/payments/p1/cancel'),
          hasLength(1));
      expect(cubit.state.undoing, isEmpty);
      expect(
          (lastAnswer().answer.cards.single as PaymentCard).cancelled, isTrue);
      // Sonraki mesajda asistan geri alindigini bilir.
      api.chat.add((_) => reply());
      cubit.send('devam');
      await settle();
      expect((api.bodies(_chat).last['history'] as List).last['text'],
          contains('THS-0148'));
    });

    test('teklif: cancel-batch', () async {
      api.chat.add((_) => reply(cards: [quoteJson()]));
      cubit.send('Teklif');
      await settle();
      api.other['POST /orders/cancel-batch'] = (_) => ok({'cancelled': 1});
      await cubit.undo(lastAnswer().answer.cards.single as QuoteCard);
      expect(api.bodies('/orders/cancel-batch').single, {
        'ids': ['o1']
      });
      expect((lastAnswer().answer.cards.single as QuoteCard).cancelled, isTrue);
    });

    test('hata kartta kalir, kayit iptal gorunmez', () async {
      api.chat.add((_) => reply(cards: [paymentJson()]));
      cubit.send('x');
      await settle();
      api.other['POST /payments/p1/cancel'] =
          (_) => apiFail(400, 'bad_request');
      final card = lastAnswer().answer.cards.single as PaymentCard;
      await cubit.undo(card);
      expect(cubit.state.undoErrors, {'p1': 'sunucu mesaji'});
      expect(
          (lastAnswer().answer.cards.single as PaymentCard).cancelled, isFalse);
    });

    test('can_cancel yoksa istek atilmaz', () async {
      api.chat.add((_) => reply(cards: [paymentJson(canCancel: false)]));
      cubit.send('x');
      await settle();
      await cubit.undo(lastAnswer().answer.cards.single as PaymentCard);
      expect(api.requests.where((r) => r.path.contains('cancel')), isEmpty);
    });
  });

  group('oturum', () {
    test('cikis ve kullanici degisimi sohbeti ve sesi siler', () async {
      api.chat.add((_) => reply(speech: 'Ses'));
      cubit.send('x', voice: true);
      await settle();
      expect(audio.playing, isTrue);
      cubit.bindUser('co1/u1');
      expect(cubit.state.entries, isNotEmpty);
      cubit.bindUser(null);
      expect(cubit.state.entries, isEmpty);
      expect(cubit.state.reading, isNull);
      expect(audio.playing, isFalse);
    });

    test('eski kullanicinin gec gelen yaniti yazilmaz', () async {
      final gate = Completer<ResponseBody>();
      api.chat.add((_) => gate.future);
      cubit.send('x', voice: true);
      cubit.bindUser('co2/u2');
      gate.complete(reply());
      await settle();
      expect(cubit.state.entries, isEmpty);
      expect(cubit.state.sending, isFalse);
      expect(audio.played, isEmpty);
    });

    test('yanit beklenirken yeni sohbet acilmaz', () async {
      final gate = Completer<ResponseBody>();
      api.chat.add((_) => gate.future);
      cubit.send('x');
      cubit.newChat();
      expect(cubit.state.entries, hasLength(1));
      gate.complete(reply());
      await settle();
      cubit.newChat();
      expect(cubit.state.entries, isEmpty);
      expect(cubit.state.speechAvailable, isTrue);
    });
  });

  group('sesli okuma', () {
    Future<void> ask({bool voice = false, String full = 'Tümü.'}) async {
      api.chat.add((_) => reply(speech: 'Özet.', full: full));
      cubit.send('x', voice: voice);
      await settle();
    }

    test('sesle sorulana kendiliginden, yaziya sessiz', () async {
      await ask();
      expect(audio.played, isEmpty);
      await ask(voice: true);
      expect(audio.played, ['mp3:Özet.']);
      expect(cubit.state.reading?.playing, isTrue);
      audio.finish();
      await settle();
      expect(cubit.state.reading, isNull);
    });

    test('tamamini oku onceki sesi keser; durdur', () async {
      await ask(voice: true);
      cubit.read(lastAnswer().id, full: true);
      await settle();
      expect(audio.played, ['mp3:Özet.', 'mp3:Tümü.']);
      expect(cubit.state.reading?.full, isTrue);
      cubit.stopReading();
      await settle();
      expect(audio.playing, isFalse);
      expect(cubit.state.reading, isNull);
    });

    test('uzun metin parca parca okunur', () async {
      final full = List.generate(200, (i) => 'Cümle $i bitti.').join(' ');
      await ask(full: full);
      cubit.read(lastAnswer().id, full: true);
      await settle();
      while (audio.playing) {
        audio.finish();
        await settle();
      }
      final parts = [for (final b in api.bodies(_speech)) b['text'] as String];
      expect(parts.length, greaterThan(1));
      expect(parts.every((p) => p.length <= 1500), isTrue);
      expect(parts.join(' '), full);
    });

    test('sayfadan cikinca susar ve gec gelen yanit okunmaz', () async {
      await ask(voice: true);
      cubit.allowAudio(false);
      expect(audio.playing, isFalse);
      await ask(voice: true);
      expect(audio.played, hasLength(1));
    });

    test('503 / 429: dugmeler gizlenir, sohbet surer', () async {
      for (final (status, code) in [
        (503, 'speech_unavailable'),
        (429, 'speech_limit')
      ]) {
        api.speechAvailable = true;
        await cubit.loadStatus();
        api.other['POST $_speech'] = (_) {
          api.speechAvailable = false;
          return apiFail(status, code);
        };
        await ask(voice: true);
        expect(cubit.state.speechAvailable, isFalse);
        expect(cubit.state.speechNotice?.entryId, lastAnswer().id);
        expect(cubit.state.sending, isFalse);
      }
      expect(cubit.state.entries, hasLength(4));
    });

    test('gecici ses hatasindan sonra durum yeniden okunur', () async {
      api.other['POST $_speech'] = (_) => apiFail(503, 'speech_unavailable');
      await ask(voice: true);
      expect(cubit.state.speechAvailable, isTrue);
      expect(cubit.state.speechNotice, isNotNull);
    });

    test('calma hatasi: sessiz not, dugmeler kalir', () async {
      audio.error = StateError('calinamadi');
      await ask(voice: true);
      expect(cubit.state.speechAvailable, isTrue);
      expect(cubit.state.speechNotice, isNotNull);
      expect(cubit.state.reading, isNull);
    });

    test('speech_available=false: istek bile atilmaz', () async {
      api.speechAvailable = false;
      await cubit.loadStatus();
      await ask(voice: true);
      expect(api.bodies(_speech), isEmpty);
    });
  });

  group('dikte', () {
    late FakeSpeech speech;
    late DictationCubit mic;
    setUp(() async {
      speech = FakeSpeech();
      mic = DictationCubit(speech);
      await mic.load();
    });

    test('canli metin, bitince beklemede kalir, devam ekler', () async {
      expect(mic.state.supported, isTrue);
      expect(speech.starts, 0);
      await mic.start();
      speech.onText('beş bin');
      expect(mic.state.phase, DictationPhase.listening);
      speech.onEnd();
      expect((mic.state.phase, mic.state.text),
          (DictationPhase.paused, 'beş bin'));
      await mic.resume();
      speech.onText('nakit');
      expect(mic.finish(), 'beş bin nakit');
      expect(mic.state.open, isFalse);
      expect(mic.state.supported, isTrue);
      expect(speech.cancels, 1);
    });

    test('izin reddi ve arka plan', () async {
      await mic.start();
      speech.onIssue(SpeechIssue.denied);
      expect((mic.state.phase, mic.state.issue),
          (DictationPhase.failed, SpeechIssue.denied));
      await mic.start();
      speech.onText('yarım');
      mic.pause();
      expect((mic.state.phase, mic.state.text, speech.cancels),
          (DictationPhase.paused, 'yarım', 1));
    });

    test('kapaninca mikrofon birakilir', () async {
      await mic.start();
      await mic.close();
      expect(speech.cancels, 1);
    });
  });
}
