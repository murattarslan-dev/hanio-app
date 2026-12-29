/// `/assistant/speech` tek istekte en fazla bu kadar karakter okur.
const kSpeechChunkMax = 1500;

/// Okunacak metni [max] karakteri asmayan parcalara boler: once cumle sonunda
/// (., !, ?, …, satir sonu), cumle tek basina uzunsa boslukta, o da yoksa sert.
/// "5.000,00" gibi tutarlar bolunmez (noktadan sonra bosluk yok).
List<String> splitSpeech(String text, {int max = kSpeechChunkMax}) {
  final out = <String>[];
  var rest = text.trim();
  while (rest.length > max) {
    // max + 1: tam sinirda biten cumlenin ardindaki bosluk da gorulsun.
    final window = rest.substring(0, max + 1);
    var cut = 0;
    for (final m in RegExp(r'[.!?…](?=\s)|\n').allMatches(window)) {
      if (m.end <= max) cut = m.end;
    }
    if (cut == 0) cut = window.lastIndexOf(RegExp(r'\s'));
    if (cut <= 0) {
      cut = max;
      // Yedek cift (emoji) ortadan kesilmesin.
      final unit = rest.codeUnitAt(cut - 1);
      if (cut > 1 && unit >= 0xD800 && unit <= 0xDBFF) cut--;
    }
    final part = rest.substring(0, cut).trim();
    if (part.isNotEmpty) out.add(part);
    rest = rest.substring(cut).trim();
  }
  if (rest.isNotEmpty) out.add(rest);
  return out;
}
