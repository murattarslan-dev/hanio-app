import 'package:bloc/bloc.dart';
import 'package:equatable/equatable.dart';

import '../../../core/network/api_error.dart';
import '../data/stock_history.dart';
import '../data/warehouse_repository.dart';

/// Grafikte ayni anda en fazla bu kadar seri (kategorik palet 8 renk).
const kMaxReportSeries = 8;

/// Filtre secilmemisken gosterilen seri sayisi (guncel miktari en yuksekler).
const kDefaultReportSeries = 5;

enum WarehouseReportStatus { loading, loaded, error }

class WarehouseReportState extends Equatable {
  const WarehouseReportState({
    this.status = WarehouseReportStatus.loading,
    this.group = StockGroup.product,
    this.range = StockRange.d90,
    this.history = StockHistory.empty,
    this.selected,
    this.slots = const {},
    this.error,
  });

  final WarehouseReportStatus status;
  final StockGroup group;
  final StockRange range;
  final StockHistory history;

  /// Kullanicinin sectigi seri anahtarlari. null = varsayilan (ilk N seri).
  final Set<String>? selected;

  /// Secili seri -> palet yuvasi. Bir seri secili kaldikca rengi degismez;
  /// yeni secilen seri bos olan en dusuk yuvayi alir.
  final Map<String, int> slots;
  final String? error;

  /// Grafikte cizilen seriler (API sirasini korur).
  List<StockSeries> get visible {
    final all = history.series;
    final sel = selected;
    if (sel == null) return all.take(kDefaultReportSeries).toList();
    return all.where((s) => sel.contains(s.key)).toList();
  }

  /// Serinin palet yuvasi (rengi). Varsayilan gorunumde API sirasi.
  int colorIndexOf(String key) {
    final slot = slots[key];
    if (slot != null) return slot;
    final i = visible.indexWhere((s) => s.key == key);
    return i < 0 ? 0 : i;
  }

  WarehouseReportState copyWith({
    WarehouseReportStatus? status,
    StockGroup? group,
    StockRange? range,
    StockHistory? history,
    Set<String>? Function()? selected,
    Map<String, int>? slots,
    String? error,
  }) =>
      WarehouseReportState(
        status: status ?? this.status,
        group: group ?? this.group,
        range: range ?? this.range,
        history: history ?? this.history,
        selected: selected != null ? selected() : this.selected,
        slots: slots ?? this.slots,
        error: error,
      );

  @override
  List<Object?> get props =>
      [status, group, range, history, selected, slots, error];
}

class WarehouseReportCubit extends Cubit<WarehouseReportState> {
  WarehouseReportCubit(this._repo, this.id)
      : super(const WarehouseReportState()) {
    load();
  }

  final WarehouseRepository _repo;
  final String id;

  Future<void> load() async {
    // Yeniden yuklemede onceki grafik korunur (soluk gosterilir).
    emit(state.copyWith(status: WarehouseReportStatus.loading));
    final group = state.group, range = state.range;
    try {
      final h = await _repo.stockHistory(id, group: group, range: range);
      if (isClosed || group != state.group || range != state.range) {
        return; // eski yanit
      }
      emit(state.copyWith(status: WarehouseReportStatus.loaded, history: h));
    } catch (e) {
      if (isClosed) return;
      emit(state.copyWith(
          status: WarehouseReportStatus.error, error: apiErrorMessage(e)));
    }
  }

  /// Gruplama degisince secim sifirlanir (anahtarlar farkli turden).
  void setGroup(StockGroup g) {
    if (g == state.group) return;
    emit(state.copyWith(
        group: g,
        history: StockHistory.empty,
        selected: () => null,
        slots: const {}));
    load();
  }

  void setRange(StockRange r) {
    if (r == state.range) return;
    emit(state.copyWith(range: r));
    load();
  }

  /// Secili serileri ayarlar; bos ya da null -> varsayilan. En fazla
  /// [kMaxReportSeries] seri tutulur.
  void setSelected(Set<String>? keys) {
    final v = (keys == null || keys.isEmpty)
        ? null
        : keys.take(kMaxReportSeries).toSet();
    if (v == null) {
      emit(state.copyWith(selected: () => null, slots: const {}));
      return;
    }
    // Ilk filtrede o an gorunen renkler korunur.
    final prev = state.selected == null
        ? {for (final s in state.visible) s.key: state.colorIndexOf(s.key)}
        : state.slots;
    final slots = {
      for (final k in v)
        if (prev.containsKey(k)) k: prev[k]!
    };
    for (final k in v) {
      if (slots.containsKey(k)) continue;
      var free = 0;
      while (slots.containsValue(free)) {
        free++;
      }
      slots[k] = free;
    }
    emit(state.copyWith(selected: () => v, slots: slots));
  }
}
