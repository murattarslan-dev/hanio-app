import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hanio_app/core/theme/app_theme.dart';
import 'package:hanio_app/core/widgets/confirm_dialog.dart';
import 'package:hanio_app/core/widgets/unsaved_changes_guard.dart';

class _Form extends StatelessWidget {
  const _Form({required this.dirty});
  final bool dirty;
  @override
  Widget build(BuildContext context) => UnsavedChangesGuard(
        dirty: dirty,
        child: const Scaffold(body: Text('form')),
      );
}

Future<void> _open(WidgetTester t, bool dirty) async {
  await t.pumpWidget(MaterialApp(
    theme: AppTheme.light(),
    home: Builder(
      builder: (ctx) => Scaffold(
        body: TextButton(
          onPressed: () => Navigator.of(ctx)
              .push(MaterialPageRoute(builder: (_) => _Form(dirty: dirty))),
          child: const Text('ac'),
        ),
      ),
    ),
  ));
  await t.tap(find.text('ac'));
  await t.pumpAndSettle();
}

void main() {
  testWidgets('temiz form geri ile onaysiz kapanir', (t) async {
    await _open(t, false);
    await t.binding.handlePopRoute();
    await t.pumpAndSettle();
    expect(find.text('form'), findsNothing);
  });

  testWidgets('kirli form geri ile onay sorar; vazgecilirse kalir', (t) async {
    await _open(t, true);
    await t.binding.handlePopRoute();
    await t.pumpAndSettle();
    expect(find.text('Değişiklikler kaydedilmedi'), findsOneWidget);
    await t.tap(find.text('Düzenlemeye dön'));
    await t.pumpAndSettle();
    expect(find.text('form'), findsOneWidget);
  });

  testWidgets('kirli form onaylanirsa kapanir', (t) async {
    await _open(t, true);
    await t.binding.handlePopRoute();
    await t.pumpAndSettle();
    await t.tap(find.text('Çık'));
    await t.pumpAndSettle();
    expect(find.text('form'), findsNothing);
  });

  testWidgets('confirmAction sonucu dondurur', (t) async {
    late BuildContext ctx;
    await t.pumpWidget(MaterialApp(
        theme: AppTheme.light(),
        home: Builder(builder: (c) {
          ctx = c;
          return const SizedBox();
        })));
    final f = confirmAction(ctx,
        title: 'Silinsin mi?', message: 'Geri alınamaz.', confirmLabel: 'Sil');
    await t.pumpAndSettle();
    await t.tap(find.text('Sil'));
    await t.pumpAndSettle();
    expect(await f, isTrue);
  });
}
