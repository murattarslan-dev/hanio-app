import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:hanio_app/l10n/l10n_merge_logic.dart';

/// lib/l10n/app_tr.arb, parcalardan (lib/l10n/parts) uretilmis haliyle ayni
/// olmali: parca degisip birlestirme unutulursa yakalanir.
void main() {
  test('app_tr.arb parcalarla guncel', () {
    final parts = <String, Map<String, dynamic>>{
      for (final f in Directory('lib/l10n/parts').listSync().whereType<File>())
        if (f.path.endsWith('.arb'))
          f.uri.pathSegments.last.replaceAll('.arb', ''):
              jsonDecode(f.readAsStringSync()) as Map<String, dynamic>,
    };
    final want =
        '${const JsonEncoder.withIndent('  ').convert(mergeArbParts(parts))}\n';
    expect(File('lib/l10n/app_tr.arb').readAsStringSync(), want,
        reason: 'dart run tool/l10n_merge.dart calistir');
  });

  test('onek ve cakisma kurali', () {
    expect(
        mergeArbParts({
          'stock_counts': {'stockCountsTitle': 'Sayımlar'},
          'common': {'commonSave': 'Kaydet', '@commonSave': {}},
        }).keys,
        ['@@locale', 'commonSave', '@commonSave', 'stockCountsTitle']);
    expect(
        () => mergeArbParts({
              'orders': {'paymentsX': 'x'}
            }),
        throwsFormatException);
  });
}
