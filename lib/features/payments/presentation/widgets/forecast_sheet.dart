import 'package:flutter/material.dart';

import '../../../../core/network/api_error.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/format.dart';
import '../../../../core/widgets/hanio_ui.dart';
import '../../data/payment_repository.dart';
import '../../logic/expense_math.dart';
import '../../payments_module.dart';

/// Tahmin satirinin eylemleri: "Gerceklesti, kaydet" formu dolu acar, "Duzenli
/// degil" kalibi gizler (geri alinabilir). Kayit girildi ya da gizlendiyse true.
/// [repository] testte mock. [onRestored]: gizleme "Geri al" ile geri
/// alininca cagrilir (cagiran listeyi yeniden yukler).
Future<bool> showForecastSheet(BuildContext context, Map<String, dynamic> json,
    {PaymentRepository? repository, VoidCallback? onRestored}) async {
  final f = ForecastEntry.fromJson(json);
  if (f == null) return false;
  final repo = repository ?? PaymentRepository();
  final messenger = ScaffoldMessenger.maybeOf(context);
  final action = await showModalBottomSheet<String>(
    context: context,
    useRootNavigator: true,
    showDragHandle: true,
    backgroundColor: context.palette.surface,
    constraints: const BoxConstraints(maxWidth: 560),
    builder: (ctx) => _ForecastSheet(entry: f),
  );
  if (!context.mounted || action == null) return false;
  if (action == 'save') {
    final ok = await context.pushNewPayment(
      direction: f.direction,
      kind: f.formKind == 'partner' ? null : f.formKind,
      customerId: f.formKind == 'partner' ? f.customerId : null,
      taxType: f.taxType,
      amount: f.amount,
      category: f.category,
      vatRate: f.vatRate,
      withholdingRate: f.withholdingRate,
    );
    return ok == true;
  }
  if (action == 'dismiss' && f.key.isNotEmpty) {
    try {
      await repo.dismissForecast(f.key);
    } catch (e) {
      messenger?.showSnackBar(SnackBar(content: Text(apiErrorMessage(e))));
      return false;
    }
    messenger?.showSnackBar(SnackBar(
      content: Text('"${f.label}" artık tahmin edilmeyecek'),
      action: SnackBarAction(
          label: 'Geri al',
          onPressed: () async {
            try {
              await repo.restoreForecast(f.key);
              onRestored?.call();
            } catch (e) {
              messenger
                  .showSnackBar(SnackBar(content: Text(apiErrorMessage(e))));
            }
          }),
    ));
    return true;
  }
  return false;
}

class _ForecastSheet extends StatelessWidget {
  const _ForecastSheet({required this.entry});
  final ForecastEntry entry;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final f = entry;
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
        child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(children: [
                const HanioChip('Tahmin',
                    tone: HanioTone.amber, icon: Icons.auto_graph),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(dayText(f.date),
                      style: TextStyle(fontSize: 13, color: p.ink3)),
                ),
              ]),
              const SizedBox(height: 10),
              Text(f.label,
                  style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                      color: p.onSurface)),
              const SizedBox(height: 4),
              Text(
                  '≈ ${f.incoming ? '' : '−'}${money(f.amount, currency: 'TRY')} · ${f.incoming ? 'düzenli tahsilat' : 'düzenli ödeme'}',
                  style: TextStyle(
                      fontSize: 14.5,
                      fontStyle: FontStyle.italic,
                      color: p.ink2)),
              const SizedBox(height: 8),
              Text(
                  'Son 6 aydaki kayıtlardan tahmin edildi. Kayıt değildir; kasaya ve toplamlara girmez.',
                  style: TextStyle(fontSize: 12.5, color: p.ink3)),
              const SizedBox(height: 16),
              SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  key: const ValueKey('forecast-save'),
                  onPressed: () => Navigator.pop(context, 'save'),
                  icon: const Icon(Icons.check),
                  label: Text(f.incoming
                      ? 'Gerçekleşti, tahsilatı gir'
                      : 'Gerçekleşti, ödemeyi gir'),
                ),
              ),
              const SizedBox(height: 8),
              if (f.key.isNotEmpty)
                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton.icon(
                    key: const ValueKey('forecast-dismiss'),
                    onPressed: () => Navigator.pop(context, 'dismiss'),
                    icon: const Icon(Icons.visibility_off_outlined),
                    label: const Text('Düzenli değil, bir daha gösterme'),
                  ),
                ),
              TextButton(
                  onPressed: () => Navigator.pop(context),
                  child: const Text('Kapat')),
            ]),
      ),
    );
  }
}
