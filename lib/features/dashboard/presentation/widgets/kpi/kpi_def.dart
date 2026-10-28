import 'package:flutter/material.dart';

import '../../../logic/kpi_layout.dart';
import 'kpi_visuals.dart';

/// Paletteki sekmeler (kartin ait oldugu modul).
enum KpiModule {
  sales('Satış', Icons.point_of_sale_outlined),
  signing('İmza & Hak', Icons.draw_outlined),
  finance('Finans', Icons.account_balance_wallet_outlined),
  stock('Stok', Icons.inventory_2_outlined),
  crm('CRM', Icons.people_alt_outlined),
  field('Saha', Icons.place_outlined),
  tasks('Görevler', Icons.checklist_outlined);

  const KpiModule(this.label, this.icon);
  final String label;
  final IconData icon;
}

/// Bir kartin metrik verisi + genel donem.
class KpiData {
  const KpiData(this.raw, {required this.period, this.loading = false});

  /// API'den gelen metrik (null: henuz yuklenmedi).
  final Map<String, dynamic>? raw;
  final String period;
  final bool loading;

  bool get failed => raw != null && raw!['error'] != null;

  dynamic operator [](String k) => raw?[k];
  double d(String k) => kd(raw?[k]);
  int i(String k) => ki(raw?[k]);
  Map<String, dynamic> m(String k) =>
      raw?[k] is Map ? Map<String, dynamic>.from(raw![k] as Map) : const {};
  List<Map<String, dynamic>> items([String k = 'items']) => kml(raw?[k]);

  /// Stat sekli: {value, prev, series:{labels, values}}
  List<double> get seriesValues => kdl(m('series')['values']);
  List<String> get seriesLabels => ksl(m('series')['labels']);
}

typedef KpiBuilder = Widget Function(
    BuildContext context, KpiSize size, KpiData data);

/// Katalogdaki tek kart tanimi. [id] API'deki metrik anahtariyla aynidir.
class KpiDef {
  const KpiDef({
    required this.id,
    required this.module,
    required this.title,
    required this.description,
    required this.icon,
    required this.sizes,
    required this.builder,
    this.snapshot = false,
    this.onTap,
  });

  final String id;
  final KpiModule module;
  final String title;
  final String description;
  final IconData icon;

  /// Desteklenen boyutlar; ilki varsayilan.
  final List<KpiSize> sizes;
  final KpiBuilder builder;

  /// true: donem filtresinden etkilenmez ("Anlık").
  final bool snapshot;
  final void Function(BuildContext context)? onTap;
}

/// Karti kabuguyla birlikte cizer (yukleniyor / hata durumlari dahil).
class KpiCardView extends StatelessWidget {
  const KpiCardView(
      {super.key,
      required this.def,
      required this.size,
      required this.data,
      this.interactive = true});
  final KpiDef def;
  final KpiSize size;
  final KpiData data;
  final bool interactive;

  @override
  Widget build(BuildContext context) {
    final Widget body;
    if (data.raw == null) {
      body = data.loading
          ? const Center(
              child: SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(strokeWidth: 2)))
          : const KpiEmpty(text: '—');
    } else if (data.failed) {
      body = const KpiEmpty(text: 'Hesaplanamadı');
    } else {
      body = def.builder(context, size, data);
    }
    return KpiFrame(
      title: def.title,
      icon: def.icon,
      snapshot: def.snapshot,
      compact: size == KpiSize.s,
      onTap:
          interactive && def.onTap != null ? () => def.onTap!(context) : null,
      child: body,
    );
  }
}
