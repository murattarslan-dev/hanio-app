import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

/// Uygulamanin yazi tipi Figtree'yi (GoogleFonts) testte gercek dosyadan
/// yukler. Yuklenmezse metinler FlutterTest yazi tipine duser: her harf
/// 1 em genisliginde kare oldugundan metin gercekten ~%60-80 daha genis olcer
/// ve tasma testleri gercekte olmayan tasmalar bulur (golden'lar da
/// anlamsizlasir).
///
/// Dosyalar `test/layout/fonts/` altinda (SIL OFL 1.1, bkz. OFL.txt);
/// google_fonts 8.1.0'in Figtree icin sabitledigi fonts.gstatic.com
/// dosyalaridir (SHA-256 asagidaki ozetlerle ayni).
///
/// Iki yol birden:
/// 1. FontLoader ile `Figtree_<varyant>` (GoogleFonts'un TextStyle'a yazdigi
///    aile) ve `Figtree` (yedek) aileleri hemen kaydedilir: ilk karede de
///    dogru olcu.
/// 2. google_fonts kendi yuklemesini "cihaz onbelleginden" yapsin diye
///    path_provider kanali gecici bir klasore yonlendirilir ve dosyalar
///    `<aile_varyant>_<ozet>.ttf` adiyla oraya konur. Boylece google_fonts
///    agdan indirmeye calismaz (testte HTTP 400 -> yakalanmamis hata).
const _hashes = {
  '300': '28bc74381fd0f9889e16b05cf2de7ec9537331bbf4b978329ddbf230bf0a9932',
  'regular': '8423cfaccddf9a150fd350b6a4361dea3e902c1311def1c7d15214912810a6e3',
  '500': '8c9862af17c0db8ae2183a3aecf89da684b88a63821c965ef346a54a967715a8',
  '600': '7a1bba78348bd3080acd2a7c3c2939a4c02950643ec1bdc256576862399a4438',
  '700': 'e18bc3968e0c25eb4925188cfa3447ccd50be785f2dc014323aaf36b4cb2bd1d',
  '800': 'd224449eee8431551400855e096615968293207ed35834bc188ee708edda82f5',
  '900': '25fa6ad43e327b6089b52f83a613fa8271a6132f6134ccfe06ec7597f6ef2e65',
  // Italikler: dosyasi yok, ayni agirligin duz dosyasi kullanilir.
  '300italic':
      '7713ef3f4894976491b101d1b68c0d61750da734d8333a6fff09bb1401a860c1',
  'italic': 'addb6f01e97126cdd6bf91a51cedcab60cacc0e7ad5daac70e4f0a165c77c70d',
  '500italic':
      'aeb1975a188aa493f614e2a9c1e1255ea0f9258792c9452dc2d07eda50dd440d',
  '600italic':
      'a68fdcec17870c610f0ec400121a151a8f838aea02d302766224d1b921c52eb3',
  '700italic':
      '2e753ef951ef276b9fa158da8735f712f32e8187710927d9beb70b46d76177b3',
  '800italic':
      '32c2171a4475823d275a861835505521a94bfe9d8a981909980e0569ddbe232f',
  '900italic':
      '140b79a0c3ebb5a27f05e7299ed7d4c270b170a2b4246a9bb463249838885e23',
};

/// Varyant -> dosyadaki agirlik.
String _weightOf(String variant) {
  final w = variant.replaceAll('italic', '');
  return w.isEmpty || w == 'regular' ? '400' : w;
}

Directory? _cacheDir;
bool _registered = false;

Future<void> loadAppFonts() async {
  TestWidgetsFlutterBinding.ensureInitialized();
  _cacheDir ??= _prepareCache();
  TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
      .setMockMethodCallHandler(
          const MethodChannel('plugins.flutter.io/path_provider'),
          (call) async => _cacheDir!.path);
  if (_registered) return;

  final fallback = FontLoader('Figtree');
  for (final w in ['300', '400', '500', '600', '700', '800', '900']) {
    fallback.addFont(Future.value(_bytes(w)));
  }
  await fallback.load();
  for (final v in _hashes.keys) {
    await (FontLoader('Figtree_$v')
          ..addFont(Future.value(_bytes(_weightOf(v)))))
        .load();
  }
  _registered = true;
}

ByteData _bytes(String weight) => ByteData.sublistView(
    File('test/layout/fonts/Figtree-$weight.ttf').readAsBytesSync());

Directory _prepareCache() {
  final dir = Directory.systemTemp.createTempSync('hanio_layout_fonts');
  for (final e in _hashes.entries) {
    File('test/layout/fonts/Figtree-${_weightOf(e.key)}.ttf')
        .copySync('${dir.path}/Figtree_${e.key}_${e.value}.ttf');
  }
  return dir;
}
