import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// CLAUDE.md "UX kurallari"nin otomatik denetimi. Kural ihlali PR'da yakalanir.

/// lib/ altindaki .dart dosyalarinin yorum olmayan satirlari.
Iterable<(String path, int line, String text)> _codeLines(String root) sync* {
  for (final f in Directory(root).listSync(recursive: true)) {
    if (f is! File || !f.path.endsWith('.dart')) continue;
    final lines = f.readAsLinesSync();
    for (var i = 0; i < lines.length; i++) {
      final t = lines[i].trim();
      if (t.startsWith('//') || t.startsWith('*') || t.startsWith('/*')) {
        continue;
      }
      // Satir sonu yorumunu at (basit: tirnak icinde // olmayan satirlar).
      final c = lines[i].indexOf(' // ');
      final code = c >= 0 && !lines[i].substring(0, c).contains("'")
          ? lines[i].substring(0, c)
          : lines[i];
      yield (f.path.replaceAll('\\', '/'), i + 1, code);
    }
  }
}

void main() {
  test('Material renk sabitleri yerine context.palette', () {
    // Colors.transparent / white / black (golge) serbest; dolgulu zeminde onPrimary.
    final re = RegExp(
        r'(?<![A-Za-z])Colors\.(red|green|blue|orange|grey|amber|teal|purple|yellow|pink|indigo|cyan|lime|brown)');
    final hits = [
      for (final (p, l, t) in _codeLines('lib'))
        if (re.hasMatch(t)) '$p:$l',
    ];
    expect(hits, isEmpty, reason: 'context.palette kullan: $hits');
  });

  test('ozellik modullerinde gomulu hex renk yok', () {
    const allowed = {
      // Imza sayfasi musterinin marka rengini (API) kagit uzerinde kullanir.
      'lib/features/signing/logic/brand_colors.dart',
    };
    final hits = [
      for (final (p, l, t) in _codeLines('lib/features'))
        if (t.contains('Color(0x') && !allowed.contains(p)) '$p:$l',
    ];
    expect(hits, isEmpty, reason: 'Palete token ekle: $hits');
  });

  test('sunum katmaninda ISO tarih metni kesilmez', () {
    // split('T') saati UTC birakir ve 2026-10-28 bicimi gosterir; dayText /
    // dateTimeText kullan. API'ye giden govde (data/) bu kuralin disinda.
    final hits = [
      for (final (p, l, t) in _codeLines('lib/features'))
        // DateTime -> API gun metni (toIso8601String) serbesttir.
        if (p.contains('/presentation/') &&
            t.contains("split('T')") &&
            !t.contains('toIso8601String()'))
          '$p:$l',
    ];
    expect(hits, isEmpty, reason: 'dayText/dateTimeText kullan: $hits');
  });

  test('kullaniciya gorunen metinde ASCII Turkce yok', () {
    // Tirnak icindeki yaygin kelimelerin ASCII yazimi (Iptal, Urun ...).
    const words = [
      'Iptal', 'Urun', 'Giris', 'Cikis', 'Kayit', 'Dogrula', 'Vazgec', //
      'Hayir', 'Duzenle', 'Tumu', 'Sirket', 'Musteri', 'Basarili', 'Lutfen',
      'Guncelle', 'Olustur', 'Degistir', 'Secilmedi', 'Kaldir', 'Yukle',
      'Odeme', 'Bulunamadi', 'Gecersiz',
    ];
    final re = RegExp("'[^']*\\b(${words.join('|')})\\b[^']*'");
    final hits = [
      for (final (p, l, t) in _codeLines('lib'))
        if (re.hasMatch(t) && !t.contains('debugPrint')) '$p:$l',
    ];
    expect(hits, isEmpty, reason: 'Turkce karakterle yaz: $hits');
  });

  test('terim sozlugundeki yasak varyantlar kullanilmaz', () {
    // docs/terimler.md: ayni kavram her ekranda ayni kelimeyle.
    final re = RegExp(
        r"'[^']*\b(Opsiyonel|opsiyonel|Ödeme Al|Ödeme al|Sürüyor)\b[^']*'");
    final hits = [
      for (final (p, l, t) in _codeLines('lib'))
        if (re.hasMatch(t)) '$p:$l: ${t.trim()}',
    ];
    expect(hits, isEmpty, reason: 'docs/terimler.md: $hits');
  });

  test('11 punto altinda yazi yok', () {
    // HanioType.micro (11) en kucuk olcektir; PDF ve cihaz cizimi haric.
    const allowed = {
      'lib/features/documents/presentation/pdf_renderer.dart',
      'lib/features/onboarding/presentation/widgets/device_frames.dart',
    };
    final re = RegExp(r'fontSize:\s*([0-9]+(?:\.[0-9]+)?)');
    final hits = <String>[];
    for (final (p, l, t) in _codeLines('lib')) {
      if (allowed.contains(p)) continue;
      for (final m in re.allMatches(t)) {
        if (double.parse(m.group(1)!) < 11) hits.add('$p:$l');
      }
    }
    expect(hits, isEmpty,
        reason: 'context.type.micro (11) ya da buyugu: $hits');
  });

  test('ekranlarda sabit fontSize yok (context.type)', () {
    // Yazi boyutu yalniz HanioType olceginden gelir. Orantili boyutlar
    // (fontSize: size * 0.34) serbest; sabit sayi yasak.
    const allowed = {
      'lib/core/theme/app_theme.dart',
      'lib/features/documents/presentation/pdf_renderer.dart',
      'lib/features/onboarding/presentation/widgets/device_frames.dart',
    };
    final re = RegExp(r'fontSize:\s*[0-9]');
    final hits = [
      for (final (p, l, t) in _codeLines('lib'))
        if (!allowed.contains(p) && re.hasMatch(t)) '$p:$l',
    ];
    expect(hits, isEmpty, reason: 'context.type.<token> kullan: $hits');
  });

  test('kullanici metinleri ARB\'de (lib/l10n/parts)', () {
    // Turkce karakterli string literal yalniz bilincli istisnalarda kalir:
    // kayda yazilan veri (iade nedeni, varsayilan kategori onerileri),
    // ornek belge verisi ve harf donusumleri. Yeni metin -> <modul>.arb.
    const allowed = {
      'lib/features/returns/logic/return_math.dart', // returnReasons: kayda yazilir
      'lib/features/payments/logic/expense_math.dart', // varsayilan kategoriler: kayda yazilir
      'lib/features/documents/presentation/demo_document.dart', // ornek veri
    };
    final re = RegExp("'[^'\$]*[\u00e7\u011f\u0131\u00f6\u015f\u00fc"
        "\u00c7\u011e\u0130\u00d6\u015e\u00dc][^']*'");
    final hits = [
      for (final (p, l, t) in _codeLines('lib'))
        if (!p.startsWith('lib/l10n/app_localizations') &&
            !allowed.contains(p) &&
            !t.contains('replaceAll(') &&
            re.hasMatch(t))
          '$p:$l: ${t.trim()}',
    ];
    expect(hits, isEmpty, reason: 'context.l10n / l10nCurrent kullan: $hits');
  });
}
