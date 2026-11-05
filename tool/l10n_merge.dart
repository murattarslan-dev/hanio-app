// Modul parcalarini (lib/l10n/parts/*.arb) tek sablon dosyada
// (lib/l10n/app_tr.arb) birlestirir. Anahtar cakismasi ya da yanlis onek
// hata verir. Kullanim: dart run tool/l10n_merge.dart [--check]
//   --check: dosyayi yazmaz; guncel degilse 1 ile cikar (CI/test).
import 'dart:convert';
import 'dart:io';

import 'package:hanio_app/l10n/l10n_merge_logic.dart';

void main(List<String> args) {
  final check = args.contains('--check');
  final dir = Directory('lib/l10n/parts');
  final parts = <String, Map<String, dynamic>>{};
  for (final f in dir.listSync().whereType<File>()) {
    if (!f.path.endsWith('.arb')) continue;
    final name = f.uri.pathSegments.last.replaceAll('.arb', '');
    parts[name] = jsonDecode(f.readAsStringSync()) as Map<String, dynamic>;
  }
  final merged = mergeArbParts(parts);
  final out = '${const JsonEncoder.withIndent('  ').convert(merged)}\n';
  final target = File('lib/l10n/app_tr.arb');
  if (check) {
    final cur = target.existsSync() ? target.readAsStringSync() : '';
    if (cur != out) {
      stderr.writeln('lib/l10n/app_tr.arb guncel degil: '
          'dart run tool/l10n_merge.dart');
      exit(1);
    }
    return;
  }
  target.writeAsStringSync(out);
  stdout.writeln('${merged.length} satir -> lib/l10n/app_tr.arb');
}
