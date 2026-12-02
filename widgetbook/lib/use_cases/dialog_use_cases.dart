import 'package:dio/dio.dart';
import 'package:material_ui/material_ui.dart';
import 'package:hanio_app/core/widgets/confirm_dialog.dart';
import 'package:hanio_app/core/widgets/expired_lot_confirm.dart';
import 'package:hanio_app/core/widgets/hanio_ui.dart';
import 'package:widgetbook/widgetbook.dart';

import '../support/sample.dart';

/// Onay diyaloglari (`confirm_dialog.dart`, `expired_lot_confirm.dart`).
List<WidgetbookNode> dialogComponents() => [
  WidgetbookComponent(
    name: 'confirmAction',
    useCases: [
      WidgetbookUseCase(
        name: 'Yıkıcı (iptal)',
        builder: (context) => CatalogPage(
          note: 'Geri dönüşsüz eylem: birincil düğme tehlike rengindedir.',
          children: [
            _DialogTrigger(
              label: 'Siparişi iptal et',
              icon: Icons.cancel_outlined,
              open: (ctx) => confirmAction(
                ctx,
                title: context.knobs.string(
                  label: 'Başlık',
                  initialValue: 'SIP-0042 iptal edilsin mi?',
                ),
                message: context.knobs.string(
                  label: 'Mesaj',
                  maxLines: 3,
                  initialValue:
                      'Sipariş iptal edilir ve teklif hakkı iade edilir. '
                      'İptal edilen sipariş yeniden açılamaz. Bu işlem geri alınamaz.',
                ),
                confirmLabel: context.knobs.string(
                  label: 'Onay etiketi',
                  initialValue: 'Siparişi iptal et',
                ),
              ),
            ),
          ],
        ),
      ),
      WidgetbookUseCase(
        name: 'Yıkıcı olmayan',
        builder: (context) => CatalogPage(
          note: 'destructive: false → birincil düğme tema renginde.',
          children: [
            _DialogTrigger(
              label: 'Kasaya teslim et',
              icon: Icons.move_down_outlined,
              open: (ctx) => confirmAction(
                ctx,
                title: 'Kasaya teslim edilsin mi?',
                message:
                    'Temsilci kasasındaki 8.450,00 TRY merkez kasaya aktarılır.',
                confirmLabel: 'Teslim et',
                destructive: false,
              ),
            ),
          ],
        ),
      ),
      WidgetbookUseCase(
        name: 'Kaydedilmemiş değişiklikler',
        builder: (context) => const CatalogPage(
          children: [
            _DialogTrigger(
              label: 'Formdan çık',
              icon: Icons.logout,
              open: confirmDiscardChanges,
            ),
          ],
        ),
      ),
    ],
  ),
  WidgetbookComponent(
    name: 'runWithExpiredConfirm',
    useCases: [
      WidgetbookUseCase(
        name: 'SKT geçmiş parti',
        builder: (context) => CatalogPage(
          note:
              'Sahte API yanıtı (400 expired_lot) ile tetiklenir; '
              '"Yine de ver" seçilirse istek allow_expired=true ile tekrarlanır.',
          children: [
            _ExpiredLotDemo(
              lots: context.knobs.string(
                label: 'Partiler',
                initialValue: 'LOT-2405A, LOT-2405B',
              ),
            ),
          ],
        ),
      ),
    ],
  ),
];

/// Diyalogu acan dugme + son sonucu.
class _DialogTrigger extends StatefulWidget {
  const _DialogTrigger({
    required this.label,
    required this.icon,
    required this.open,
  });

  final String label;
  final IconData icon;
  final Future<bool> Function(BuildContext context) open;

  @override
  State<_DialogTrigger> createState() => _DialogTriggerState();
}

class _DialogTriggerState extends State<_DialogTrigger> {
  bool? _result;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        HanioButton(
          widget.label,
          icon: widget.icon,
          onPressed: () async {
            final ok = await widget.open(context);
            if (mounted) setState(() => _result = ok);
          },
        ),
        const SizedBox(height: 10),
        Text(
          _result == null
              ? 'Sonuç: —'
              : 'Sonuç: ${_result! ? 'onaylandı' : 'vazgeçildi'}',
        ),
      ],
    );
  }
}

class _ExpiredLotDemo extends StatefulWidget {
  const _ExpiredLotDemo({required this.lots});
  final String lots;

  @override
  State<_ExpiredLotDemo> createState() => _ExpiredLotDemoState();
}

class _ExpiredLotDemoState extends State<_ExpiredLotDemo> {
  String _log = 'Henüz teslimat yapılmadı.';

  Future<String> _deliver(bool allowExpired) async {
    await Future<void>.delayed(const Duration(milliseconds: 300));
    if (!allowExpired) {
      final req = RequestOptions(path: '/orders/o1/deliveries');
      throw DioException(
        requestOptions: req,
        response: Response(
          requestOptions: req,
          statusCode: 400,
          data: {
            'error': {
              'code': 'expired_lot',
              'message': "SKT'si gecmis: ${widget.lots}",
            },
          },
        ),
      );
    }
    return 'Teslimat kaydedildi (allow_expired=true).';
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        HanioButton(
          'Teslimat yap',
          icon: Icons.local_shipping_outlined,
          onPressed: () async {
            final r = await runWithExpiredConfirm<String>(context, _deliver);
            if (mounted) setState(() => _log = r ?? 'Kullanıcı vazgeçti.');
          },
        ),
        const SizedBox(height: 10),
        Text(_log),
      ],
    );
  }
}
