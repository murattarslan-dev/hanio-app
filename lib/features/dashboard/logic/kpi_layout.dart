/// Dashboard KPI izgarasinin saf mantigi: boyutlar, yerlesim (packing),
/// duzen dogrulama ve duzenleme islemleri. Widget bilmez; test edilir.
library;

/// Kart boyutu. S: 1x1 (dar), W: 2x1 (genis), L: 2x2 (buyuk).
enum KpiSize { s, w, l }

extension KpiSizeX on KpiSize {
  int get cols => this == KpiSize.s ? 1 : 2;
  int get rows => this == KpiSize.l ? 2 : 1;

  /// API'deki kod ("S" | "W" | "L").
  String get code =>
      switch (this) { KpiSize.s => 'S', KpiSize.w => 'W', KpiSize.l => 'L' };

  String get label => switch (this) {
        KpiSize.s => 'Dar',
        KpiSize.w => 'Geniş',
        KpiSize.l => 'Büyük'
      };

  static KpiSize? fromCode(Object? code) => switch (code) {
        'S' => KpiSize.s,
        'W' => KpiSize.w,
        'L' => KpiSize.l,
        _ => null,
      };
}

/// Duzendeki tek kart: kart id'si (= metrik anahtari) + secilen boyut.
class KpiSlot {
  const KpiSlot(this.id, this.size);
  final String id;
  final KpiSize size;

  KpiSlot withSize(KpiSize s) => KpiSlot(id, s);

  Map<String, dynamic> toJson() => {'id': id, 'size': size.code};

  @override
  bool operator ==(Object other) =>
      other is KpiSlot && other.id == id && other.size == size;

  @override
  int get hashCode => Object.hash(id, size);

  @override
  String toString() => '$id:${size.code}';
}

/// Izgaradaki yerlesim (hucre koordinatlari).
class KpiPlacement {
  const KpiPlacement(this.slot, this.row, this.col, this.width, this.height);
  final KpiSlot slot;
  final int row;
  final int col;
  final int width;
  final int height;
}

/// Kartlari sirayla, sol-ust'ten baslayarak ilk sigdiklari bosluga yerlestirir
/// (Android ana ekrani gibi "dense" yerlesim: geride kalan bosluklar sonraki
/// dar kartlarla doldurulur). Kart genisligi sutun sayisini asarsa kirpilir.
List<KpiPlacement> packKpiGrid(List<KpiSlot> slots, int columns) {
  assert(columns > 0);
  final occupied = <List<bool>>[];
  bool free(int r, int c, int w, int h) {
    if (c + w > columns) return false;
    for (var y = r; y < r + h; y++) {
      if (y >= occupied.length) continue;
      for (var x = c; x < c + w; x++) {
        if (occupied[y][x]) return false;
      }
    }
    return true;
  }

  void mark(int r, int c, int w, int h) {
    while (occupied.length < r + h) {
      occupied.add(List<bool>.filled(columns, false));
    }
    for (var y = r; y < r + h; y++) {
      for (var x = c; x < c + w; x++) {
        occupied[y][x] = true;
      }
    }
  }

  final out = <KpiPlacement>[];
  for (final s in slots) {
    final w = s.size.cols.clamp(1, columns);
    final h = s.size.rows;
    var placed = false;
    for (var r = 0; !placed; r++) {
      for (var c = 0; c + w <= columns; c++) {
        if (free(r, c, w, h)) {
          mark(r, c, w, h);
          out.add(KpiPlacement(s, r, c, w, h));
          placed = true;
          break;
        }
      }
    }
  }
  return out;
}

/// Yerlesimin kapladigi satir sayisi.
int kpiGridRows(List<KpiPlacement> placements) =>
    placements.fold(0, (m, p) => p.row + p.height > m ? p.row + p.height : m);

/// API/onbellekten gelen ham duzeni dogrular: bilinmeyen kartlar ve tekrarlar
/// atilir, kartin desteklemedigi boyut kartin varsayilan boyutuna cekilir.
/// [allowed]: kart id -> desteklenen boyutlar (ilki varsayilan).
List<KpiSlot> sanitizeKpiLayout(
    Object? raw, Map<String, List<KpiSize>> allowed) {
  if (raw is! List) return const [];
  final seen = <String>{};
  final out = <KpiSlot>[];
  for (final e in raw) {
    if (e is! Map) continue;
    final id = e['id'];
    if (id is! String || seen.contains(id)) continue;
    final sizes = allowed[id];
    if (sizes == null || sizes.isEmpty) continue;
    final size = KpiSizeX.fromCode(e['size']);
    seen.add(id);
    out.add(
        KpiSlot(id, size != null && sizes.contains(size) ? size : sizes.first));
  }
  return out;
}

/// [from] sirasindaki karti [to] sirasina tasir.
List<KpiSlot> moveKpiSlot(List<KpiSlot> slots, int from, int to) {
  if (from < 0 ||
      from >= slots.length ||
      to < 0 ||
      to >= slots.length ||
      from == to) {
    return slots;
  }
  final out = [...slots];
  final s = out.removeAt(from);
  out.insert(to, s);
  return out;
}

/// Karti, desteklenen boyutlar arasinda bir sonrakine gecirir.
List<KpiSlot> cycleKpiSize(
    List<KpiSlot> slots, String id, List<KpiSize> sizes) {
  if (sizes.length < 2) return slots;
  return [
    for (final s in slots)
      if (s.id == id)
        s.withSize(sizes[(sizes.indexOf(s.size) + 1) % sizes.length])
      else
        s,
  ];
}

/// Karti ekler (zaten varsa degistirmez: her kart dashboard'da tektir).
List<KpiSlot> addKpiSlot(List<KpiSlot> slots, KpiSlot slot) =>
    slots.any((s) => s.id == slot.id) ? slots : [...slots, slot];

List<KpiSlot> removeKpiSlot(List<KpiSlot> slots, String id) => [
      for (final s in slots)
        if (s.id != id) s
    ];

/// Duzende hic kayit olmayan kullanicinin gordugu baslangic duzeni.
const kDefaultKpiLayout = <KpiSlot>[
  KpiSlot('sales.revenue', KpiSize.w),
  KpiSlot('finance.collected', KpiSize.s),
  KpiSlot('finance.overdue', KpiSize.s),
  KpiSlot('tasks.mine', KpiSize.l),
  KpiSlot('sales.trend', KpiSize.l),
  KpiSlot('crm.partners', KpiSize.w),
  KpiSlot('sales.payment_status', KpiSize.w),
  KpiSlot('sales.recent', KpiSize.l),
];
