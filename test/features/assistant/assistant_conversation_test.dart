import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hanio_app/features/assistant/data/assistant_cards.dart';
import 'package:hanio_app/features/assistant/data/assistant_repository.dart';
import 'package:hanio_app/features/assistant/logic/assistant_cubit.dart';
import 'package:hanio_app/features/assistant/logic/assistant_failure.dart';
import 'package:hanio_app/features/assistant/logic/saved_chat.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support.dart';

const _chat = '/assistant/chat';
const _close = '/assistant/conversation/close';

void main() {
  late FakeAssistantApi api;
  late AssistantCubit cubit;

  AssistantCubit newCubit() {
    var n = 0, c = 0;
    return AssistantCubit(AssistantRepository(), FakeAudio(),
        newId: () => 'id-${++n}',
        newConversationId: () => 'yerel-${++c}',
        pollEvery: Duration.zero)
      ..bindUser('co1/u1');
  }

  setUp(() async {
    api = await setupFakeApi();
    api.notice = noticeJson(accepted: true);
    cubit = newCubit();
  });
  tearDown(() => cubit.close());

  Future<void> settle() async {
    for (var i = 0; i < 20; i++) {
      await pumpEventQueue();
    }
  }

  AssistantEntry answer() =>
      cubit.state.entries.whereType<AssistantEntry>().last;

  group('geri acma', () {
    test('kapanip acilan uygulama sohbeti sunucudan surdurur', () async {
      api.saved = savedJson([
        savedMessage('m1', 'Yılmaz’dan 5.000 aldım',
            reply: 'Hangi müşteri?', awaiting: 'choice', cards: [choiceJson()]),
      ]);
      await cubit.loadStatus();
      expect(cubit.state.ready, isTrue);
      expect(cubit.state.entries, hasLength(2));
      expect(answer().answer.cards.single, isA<ChoiceCard>());
      expect(cubit.unfinished, UnfinishedWork.awaiting);
      api.chat.add((_) => reply());
      cubit.send('Yılmaz İnşaat',
          selection: (type: 'customer', id: 'c3', label: 'Yılmaz İnşaat'));
      await settle();
      final b = api.bodies(_chat).single;
      expect(b['conversation_id'], 'sunucu-1');
      expect((b['history'] as List).map((h) => (h as Map)['text']),
          ['Yılmaz’dan 5.000 aldım', 'Hangi müşteri?']);
    });

    test('okunana kadar hazir degil; hata + tekrar dene', () async {
      final gate = Completer<ResponseBody>();
      api.other['GET /assistant/conversation'] = (_) => gate.future;
      final load = cubit.loadStatus();
      await settle();
      expect(cubit.state.ready, isFalse);
      gate.complete(apiFail(500, 'internal'));
      await load;
      expect((cubit.state.ready, cubit.state.statusFailure),
          (false, AssistantFailure.failed));
      api.other.clear();
      api.saved = savedJson([savedMessage('m1', 'selam', reply: 'Merhaba.')]);
      await cubit.loadStatus();
      expect((cubit.state.ready, cubit.state.statusFailure), (true, null));
      expect(cubit.state.entries, hasLength(2));
    });

    test('suren istek: sonucu sunucudan gelir, yeniden gonderilmez', () async {
      api.saved = savedJson([savedMessage('m1', 'x', state: 'running')]);
      await cubit.loadStatus();
      expect(cubit.state.sending, isTrue);
      expect(cubit.send('ikinci'), isFalse);
      api.saved = savedJson([
        savedMessage('m1', 'x', reply: 'Girdim.', cards: [paymentJson()])
      ]);
      await Future<void>.delayed(const Duration(milliseconds: 20));
      await settle();
      expect(cubit.state.sending, isFalse);
      expect(answer().answer.reply, 'Girdim.');
      expect(api.bodies(_chat), isEmpty);
    });

    test('hatali mesaj ayni request_id ve onayla yeniden denenir', () async {
      api.saved = savedJson([
        savedMessage('m1', 'ilk', reply: 'Merhaba.'),
        savedMessage('m2', 'Onayla',
            state: 'failed',
            error: 'assistant_failed',
            confirmation: {'id': 'k1', 'decision': 'confirm'}),
      ]);
      await cubit.loadStatus();
      expect(cubit.unfinished, UnfinishedWork.unanswered);
      api.chat.add((_) => reply());
      cubit.retry('m2');
      await settle();
      final b = api.bodies(_chat).single;
      expect(b['request_id'], 'm2');
      expect(b['confirmation'], {'id': 'k1', 'decision': 'confirm'});
      expect(b['history'], hasLength(2));
    });

    test('yarida kalan: kart varsa gosterilir, yoksa tekrar denenmez',
        () async {
      api.saved = savedJson([
        savedMessage('m1', 'a', state: 'partial', cards: [paymentJson()]),
        savedMessage('m2', 'b', state: 'partial', error: 'request_interrupted'),
      ]);
      await cubit.loadStatus();
      final e = cubit.state.entries;
      expect((e[1] as AssistantEntry).partial, isTrue);
      expect((e[2] as UserEntry).failure, AssistantFailure.interrupted);
    });

    test('kartlarin bugunku durumu: iptal, onayli, silinmis', () async {
      api.saved = savedJson([
        savedMessage('m1', 'a', reply: 'Tamam.', cards: [
          {...paymentJson(), 'status': 'cancelled', 'can_cancel': false},
          {...quoteJson(), 'status': 'confirmed', 'can_cancel': false},
          {...paymentJson(id: 'p2'), 'status': 'deleted', 'can_cancel': false},
        ])
      ]);
      await cubit.loadStatus();
      final c = answer().answer.cards.cast<RecordCard>();
      expect([for (final x in c) (x.cancelled, x.deleted)],
          [(true, false), (false, false), (false, true)]);
      expect((c[1] as QuoteCard).isDraft, isFalse);
    });

    test('eski API (404) ve bilgilendirmesiz API: eskisi gibi', () async {
      api.conversations = false;
      await cubit.loadStatus();
      expect(cubit.state.ready, isTrue);
      api.chat.add((_) => reply());
      cubit.send('x');
      await settle();
      expect(await cubit.newChat(), isTrue);
      expect(cubit.state.entries, isEmpty);
      api.notice = null;
      cubit.bindUser('co1/u2');
      final n = api.requests.length;
      await cubit.loadStatus();
      expect(api.requests, hasLength(n + 1)); // yalniz durum
    });

    test('istemci metnini bildigi bilgilendirme surumunu bildirir', () async {
      await cubit.loadStatus();
      expect(
          api.requests
              .firstWhere((r) => r.path == '/assistant/status')
              .queryParameters,
          {'notice': kAssistantNoticeVersion});
    });

    test('cihaza sohbet yazilmaz', () async {
      await cubit.loadStatus();
      api.chat.add((_) => reply(text: 'GIZLI yanit'));
      cubit.send('GIZLI mesaj');
      cubit.draft = 'GIZLI taslak';
      await settle();
      final p = await SharedPreferences.getInstance();
      expect([for (final k in p.getKeys()) '$k ${p.get(k)}'].join(),
          isNot(contains('GIZLI')));
    });
  });

  group('birlestirme', () {
    test('ulasmamis mesaj kalir, biten sohbetin satirlari gider', () async {
      await cubit.loadStatus();
      api.chat.add((_) => reply(text: 'bir'));
      cubit.send('m1');
      await settle();
      api.chat.add(offline);
      cubit.send('m2');
      await settle();
      final local = cubit.state.entries;
      final saved = savedEntries((
        id: 'yerel-1',
        more: false,
        messages: [
          SavedMessage.fromJson(savedMessage('id-1', 'm1', reply: 'bir'))
        ]
      ));
      expect([for (final e in mergeEntries(saved, local)) e.id],
          ['id-1', 'a-id-1', 'id-2']);
      expect([
        for (final e in mergeEntries(
            savedEntries((
              id: 'yerel-1',
              more: false,
              messages: [
                SavedMessage.fromJson(savedMessage('z', 'yeni', reply: 'y'))
              ]
            )),
            local))
          e.id
      ], [
        'z',
        'a-z',
        'id-2'
      ]);
    });
  });

  group('yeni sohbet', () {
    Future<void> ask({String? awaiting}) async {
      await cubit.loadStatus();
      api.chat.add((_) => reply(awaiting: awaiting));
      cubit.send('x');
      await settle();
    }

    test('sunucuda kapatilir; kapatilamazsa sohbet kalir', () async {
      await ask();
      expect(cubit.unfinished, isNull);
      api.other['POST $_close'] = offline;
      cubit.draft = 'taslak';
      expect(await cubit.newChat(), isFalse);
      expect(cubit.state.entries, hasLength(2));
      expect((cubit.state.closing, cubit.draft), (false, 'taslak'));
      api.other.clear();
      expect(await cubit.newChat(), isTrue);
      expect(api.bodies(_close).last, {'conversation_id': 'yerel-1'});
      expect(cubit.state.entries, isEmpty);
      expect(cubit.draft, isEmpty);
    });

    test('kapatilirken mesaj gonderilmez, kullanici degisirse yazilmaz',
        () async {
      await ask();
      final gate = Completer<ResponseBody>();
      api.other['POST $_close'] = (_) => gate.future;
      final close = cubit.newChat();
      expect(cubit.send('y'), isFalse);
      cubit.bindUser('co2/u2');
      gate.complete(ok({'closed': true}));
      expect(await close, isFalse);
    });

    test('yarim is turleri', () async {
      expect(unfinishedWork(const [], ''), isNull);
      expect(unfinishedWork(const [], ' taslak '), UnfinishedWork.draft);
      await ask(awaiting: 'question');
      expect(cubit.unfinished, UnfinishedWork.awaiting);
      api.chat.add((_) => reply(awaiting: 'confirm', cards: [confirmJson()]));
      cubit.send('x');
      await settle();
      expect(cubit.unfinished, UnfinishedWork.confirm);
      // Metindeki soru isareti tek basina yarim is degildir; bilgi API'den.
      api.chat.add((_) => reply(text: 'Başka bir şey ister misin?'));
      cubit.send('x');
      await settle();
      expect(cubit.unfinished, isNull);
    });
  });

  group('sessizlik', () {
    test('biten sohbet ekrandan kalkar, yazilan metin kalir', () async {
      await cubit.loadStatus();
      api.chat.add((_) => reply());
      cubit.send('x');
      await settle();
      cubit.draft = 'yarım cümle';
      api.ended = true;
      await cubit.refresh();
      expect(cubit.state.entries, isEmpty);
      expect(cubit.state.ready, isTrue);
      expect(cubit.draft, 'yarım cümle');
      expect(api.requests.last.queryParameters, {'current': 'yerel-1'});
      api.chat.add((_) => reply());
      cubit.send('yeni');
      await settle();
      expect(api.bodies(_chat).last['conversation_id'], isNot('yerel-1'));
      expect(api.bodies(_chat).last['history'], isEmpty);
    });

    test('sunucuya ulasmamis mesaj varken ekran bosalmaz', () async {
      await cubit.loadStatus();
      api.chat.add(offline);
      cubit.send('x');
      await settle();
      api.ended = true;
      await cubit.refresh();
      expect(cubit.state.entries, hasLength(1));
    });

    test('gonderirken bitmis cikarsa eski satirlar ekrandan da gider',
        () async {
      await cubit.loadStatus();
      api.chat.add((_) => reply(text: 'eski'));
      cubit.send('bir');
      await settle();
      api.chat.add((_) => reply(text: 'yeni', restarted: true));
      cubit.send('iki');
      await settle();
      expect([for (final e in cubit.state.entries) e.id], ['id-2', 'a-id-2']);
      // Hatada da ayni.
      api.chat.add((_) => apiFail(502, 'assistant_failed', {
            'cards': <Object>[],
            'conversation': {'restarted': true, 'expires_in': null},
          }));
      cubit.send('üç');
      await settle();
      expect([for (final e in cubit.state.entries) e.id], ['id-3']);
    });

    test('ekran acikken sure dolunca sunucuya sorulur', () async {
      await cubit.loadStatus();
      api.chat.add((_) => reply(expiresIn: 0));
      cubit.send('x');
      api.ended = true;
      await Future<void>.delayed(const Duration(milliseconds: 20));
      await settle();
      expect(cubit.state.entries, isEmpty);
    });
  });

  group('onay', () {
    Future<ConfirmCard> propose() async {
      await cubit.loadStatus();
      api.chat.add((_) => reply(awaiting: 'confirm', cards: [confirmJson()]));
      cubit.send('Murattan 1000 lira nakit');
      await settle();
      return answer().answer.cards.single as ConfirmCard;
    }

    test('onayla: karar gider, kart "onaylandi" olur, ikinci kez gitmez',
        () async {
      final card = await propose();
      expect(card.record, isA<PaymentCard>());
      expect(card.contactName, 'Murat Arslan');
      final gate = Completer<ResponseBody>();
      api.chat.add((_) => gate.future);
      expect(cubit.decide(card, confirm: true), isTrue);
      expect(cubit.decide(card, confirm: true), isFalse);
      gate.complete(reply(text: 'Tahsilat kaydedildi.', cards: [
        paymentJson()
      ], confirmations: [
        {'id': 'k1', 'status': 'done'}
      ]));
      await settle();
      final b = api.bodies(_chat);
      expect(b, hasLength(2));
      expect(b.last['confirmation'], {'id': 'k1', 'decision': 'confirm'});
      expect(b.last['message'], 'Onayla');
      final first = cubit.state.entries[1] as AssistantEntry;
      final done = first.answer.cards.single as ConfirmCard;
      expect(done.status, ConfirmStatus.done);
      expect(cubit.decide(done, confirm: true), isFalse);
      expect(answer().answer.cards.single, isA<PaymentCard>());
    });

    test('vazgec ve yeni ozetin eskiyi gecersiz kilmasi', () async {
      final card = await propose();
      api.chat.add((_) => reply(awaiting: 'confirm', cards: [
            confirmJson(id: 'k2')
          ], confirmations: [
            {'id': 'k1', 'status': 'superseded'}
          ]));
      cubit.send('1500 olsun');
      await settle();
      expect(
          ((cubit.state.entries[1] as AssistantEntry).answer.cards.single
                  as ConfirmCard)
              .status,
          ConfirmStatus.superseded);
      api.chat.add((_) => reply(confirmations: [
            {'id': 'k2', 'status': 'cancelled'}
          ]));
      cubit.decide(answer().answer.cards.single as ConfirmCard, confirm: false);
      await settle();
      expect(api.bodies(_chat).last['confirmation'],
          {'id': 'k2', 'decision': 'cancel'});
      expect(card.id, 'k1');
    });

    test('geri acilan kart calisir; bilinmeyen durum calismaz', () async {
      api.saved = savedJson([
        savedMessage('m1', 'x', awaiting: 'confirm', cards: [confirmJson()]),
      ]);
      await cubit.loadStatus();
      expect(cubit.unfinished, UnfinishedWork.confirm);
      api.chat.add((_) => reply());
      expect(
          cubit.decide(answer().answer.cards.single as ConfirmCard,
              confirm: true),
          isTrue);
      final odd = AssistantCard.parseAll([
        {...confirmJson(), 'status': 'baska'}
      ]).single as ConfirmCard;
      expect(odd.status, ConfirmStatus.expired);
      expect(
          AssistantCard.parseAll([
            {...confirmJson(), 'action': 'bilinmeyen'}
          ]),
          isEmpty);
    });

    test('yazili onay yalniz ekrandaki son karta baglanir', () async {
      await propose();
      api.chat.add(offline);
      cubit.send('1500 olsun');
      await settle();
      expect(api.bodies(_chat).last['seen_confirmation'], 'k1');
      // Yanit ulasmadi ve sohbet tazelenemedi: neyin onaylandigi belirsiz.
      expect(cubit.state.entries.last, isA<UserEntry>());
      api.chat.add(
          (_) => reply(awaiting: 'confirm', cards: [confirmJson(id: 'k2')]));
      cubit.send('tamam');
      await settle();
      expect(api.bodies(_chat).last.containsKey('seen_confirmation'), isTrue);
      expect(api.bodies(_chat).last['seen_confirmation'], isNull);
      api.chat.add((_) => reply());
      cubit.send('tamam');
      await settle();
      expect(api.bodies(_chat).last['seen_confirmation'], 'k2');
    });

    test('yaniti kaybolan mesajdan sonra guncel ozet sunucudan gelir',
        () async {
      await propose();
      api.chat.add((o) {
        // API isledi, yeni ozeti sakladi; yanit telefona ulasmadi.
        final sent = (o.data as Map)['request_id'] as String;
        api.saved = {
          ...savedJson([
            savedMessage('id-1', 'Murattan 1000 lira nakit',
                awaiting: 'confirm',
                cards: [confirmJson(status: 'superseded')]),
            savedMessage(sent, '1500 olsun',
                awaiting: 'confirm', cards: [confirmJson(id: 'k2')]),
          ]),
          'id': 'yerel-1',
        };
        return offline(o);
      });
      cubit.send('1500 olsun');
      await settle();
      expect(cubit.state.entries, hasLength(4));
      expect((answer().answer.cards.single as ConfirmCard).id, 'k2');
      final first = cubit.state.entries[1] as AssistantEntry;
      expect((first.answer.cards.single as ConfirmCard).status,
          ConfirmStatus.superseded);
      api.chat.add((_) => reply());
      cubit.send('tamam');
      await settle();
      expect(api.bodies(_chat).last['seen_confirmation'], 'k2');
    });
  });
}
