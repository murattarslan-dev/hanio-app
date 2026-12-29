import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:hanio_app/features/assistant/data/assistant_cards.dart';
import 'package:hanio_app/features/assistant/data/speech_input.dart';
import 'package:hanio_app/features/assistant/logic/icon_motion.dart';
import 'package:hanio_app/features/assistant/logic/request_id.dart';
import 'package:hanio_app/features/assistant/logic/speech_text.dart';
import 'package:hanio_app/features/auth/data/auth_repository.dart';
import 'package:hanio_app/core/di/locator.dart';

import 'support.dart';

void main() {
  group('kartlar', () {
    test('sozlesmedeki bes tur okunur', () {
      final cards = AssistantCard.parseAll([
        paymentJson(),
        quoteJson(),
        choiceJson(),
        customerJson(),
        listJson(),
      ]);
      expect(cards, hasLength(5));
      final p = cards[0] as PaymentCard;
      expect((p.amount, p.code, p.canCancel, p.cancelled, p.customerBalance),
          (5000, 'THS-0148', true, false, 12500));
      final q = cards[1] as QuoteCard;
      expect((q.items.length, q.grandTotal, q.equalInstallments),
          (2, 13200, true));
      final c = cards[2] as ChoiceCard;
      expect((
        c.kind,
        c.options.first.badge,
        c.options.last.badge
      ), (
        'customer',
        'Gecikmiş',
        null,
      ));
      expect((cards[3] as CustomerCard).overdueAmount, 12000);
      final l = cards[4] as ListCard;
      expect((l.more, l.rows.first.target, l.rows.last.target),
          (true, (type: 'visit', id: 'v1'), null));
    });

    test('bilinmeyen tur, kimliksiz kayit ve bozuk veri yok sayilir', () {
      expect(
          AssistantCard.parseAll([
            {'type': 'grafik', 'id': '1'},
            {'type': 'payment'},
            'metin',
            null,
            paymentJson(),
          ]),
          hasLength(1));
      expect(AssistantCard.parseAll(null), isEmpty);
      expect(AssistantCard.parseAll({'type': 'payment'}), isEmpty);
    });

    test('iptal: eski bakiye gosterilmez, geri al kapanir', () {
      final c = (AssistantCard.parseAll([paymentJson()]).single as PaymentCard)
          .asCancelled();
      expect(
          (c.cancelled, c.canCancel, c.customerBalance), (true, false, null));
    });

    test('esit olmayan taksitler', () {
      final j = quoteJson();
      (j['installments'] as List)[2]['amount'] = 4400.01;
      final q = AssistantCard.parseAll([j]).single as QuoteCard;
      expect(q.equalInstallments, isFalse);
    });
  });

  test('request_id: UUID v4 ve her seferinde farkli', () {
    final ids = {for (var i = 0; i < 200; i++) newRequestId(Random(i))};
    expect(ids, hasLength(200));
    for (final id in ids) {
      expect(
          id,
          matches(RegExp(r'^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-'
              r'[89ab][0-9a-f]{3}-[0-9a-f]{12}$')));
    }
  });

  group('splitSpeech', () {
    test('kisa metin tek parca, bos metin parca vermez', () {
      expect(splitSpeech(' Merhaba. '), ['Merhaba.']);
      expect(splitSpeech('  '), isEmpty);
    });
    test('cumle sonunda boler, tutari bolmez', () {
      expect(splitSpeech('Tutar 5.000,00 TRY. Bitti.', max: 22),
          ['Tutar 5.000,00 TRY.', 'Bitti.']);
      expect(splitSpeech('Tutar 5.000,00 TRY', max: 10),
          ['Tutar', '5.000,00', 'TRY']);
    });
    test('hicbir parca siniri asmaz, metin kaybolmaz', () {
      final text = List.generate(400, (i) => 'Cümle $i bitti.').join(' ');
      final parts = splitSpeech(text);
      expect(parts.length, greaterThan(1));
      expect(parts.every((p) => p.length <= kSpeechChunkMax), isTrue);
      expect(parts.join(' '), text);
      expect(splitSpeech('a' * 3200).map((p) => p.length), [1500, 1500, 200]);
    });
    test('emoji ortadan bolunmez', () {
      expect(splitSpeech('ab😀cd', max: 3), ['ab', '😀c', 'd']);
    });
  });

  test('konusma tanima hata kodlari', () {
    expect(speechIssueOf('not-allowed'), SpeechIssue.denied);
    expect(speechIssueOf('error_permission'), SpeechIssue.denied);
    expect(speechIssueOf('error_network_timeout'), SpeechIssue.network);
    expect(speechIssueOf('error_no_match'), isNull);
    expect(speechIssueOf('no-speech'), isNull);
    expect(speechIssueOf('error_busy'), SpeechIssue.other);
  });

  group('ikon hareketi', () {
    test('bosta: 6 sn sonra yalniz goz kirpar, arada kare istemez', () {
      final rest = IconPose.at(AssistantMood.idle, 7);
      expect(rest.lookX, 0);
      expect(rest.eyeOpen, 1);
      expect(rest.headAngle, IconPose.at(AssistantMood.idle, 0).headAngle);
      expect(IconPose.nextFrameIn(AssistantMood.idle, 8.5), greaterThan(3));
      expect(IconPose.at(AssistantMood.idle, 4.2 * .955).eyeOpen,
          closeTo(.12, .001));
    });
    test('bir dongude cizilen kare sayisi dusuk kalir', () {
      var t = 0.0, frames = 0;
      while (t < 29.4) {
        t += IconPose.nextFrameIn(AssistantMood.idle, t);
        frames++;
      }
      // 60 fps'te 1764 kare olurdu.
      expect(frames, lessThan(200));
    });
    test('dusunurken yukari bakar', () {
      expect(IconPose.at(AssistantMood.thinking, .8).lookX, closeTo(4, .001));
      expect(IconPose.at(AssistantMood.thinking, .8).lookY, closeTo(-3, .001));
    });
  });

  group('assistant_enabled bayragi (/auth/me)', () {
    Future<bool?> flag(Map<String, dynamic> data) async {
      final api = await setupFakeApi();
      api.other['GET /auth/me'] = (_) => ok(data);
      return (await AuthRepository(sl(), sl()).me())!.assistantEnabled;
    }

    const user = {'id': 'u1', 'company_id': 'co1', 'name': 'Murat'};
    test('sirkette acik', () async {
      expect(
          await flag({
            'user': user,
            'company': {'assistant_enabled': true}
          }),
          isTrue);
    });
    test('kapali ya da eski API: kapali', () async {
      expect(
          await flag({
            'user': user,
            'company': {'assistant_enabled': false}
          }),
          isFalse);
      expect(
          await flag({'user': user, 'company': <String, dynamic>{}}), isFalse);
      expect(await flag({'user': user}), isFalse);
    });
  });
}
