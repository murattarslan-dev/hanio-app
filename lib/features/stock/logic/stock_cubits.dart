import 'package:bloc/bloc.dart';

import '../../../core/network/api_error.dart';
import '../data/stock_repository.dart';

/// Sayfali liste durumu (giris belgeleri, sayimlar).
class PagedState {
  const PagedState(
      {this.loading = true,
      this.items = const [],
      this.total = 0,
      this.page = 1,
      this.filter = '',
      this.error});

  final bool loading;
  final List<Map<String, dynamic>> items;
  final int total;
  final int page;
  final String filter;
  final String? error;

  static const pageSize = 20;
}

/// Giris belgeleri listesi. filter: '' | active | cancelled.
class ReceiptListCubit extends Cubit<PagedState> {
  ReceiptListCubit(this._repo, {this.warehouseId}) : super(const PagedState());
  final StockRepository _repo;
  final String? warehouseId;

  Future<void> load({int? page}) async {
    final s = state;
    final pg = page ?? s.page;
    emit(
        PagedState(items: s.items, total: s.total, page: pg, filter: s.filter));
    try {
      final r = await _repo.receipts(
          warehouseId: warehouseId, status: s.filter, page: pg);
      emit(PagedState(
          loading: false,
          items: r.items,
          total: r.total,
          page: pg,
          filter: s.filter));
    } catch (e) {
      emit(PagedState(
          loading: false, filter: s.filter, error: apiErrorMessage(e)));
    }
  }

  void setFilter(String f) {
    emit(PagedState(filter: f));
    load(page: 1);
  }
}

/// Sayim listesi. filter: '' | draft | completed | cancelled.
class CountListCubit extends Cubit<PagedState> {
  CountListCubit(this._repo, {this.warehouseId}) : super(const PagedState());
  final StockRepository _repo;
  final String? warehouseId;

  Future<void> load({int? page}) async {
    final s = state;
    final pg = page ?? s.page;
    emit(
        PagedState(items: s.items, total: s.total, page: pg, filter: s.filter));
    try {
      final r = await _repo.counts(
          warehouseId: warehouseId, status: s.filter, page: pg);
      emit(PagedState(
          loading: false,
          items: r.items,
          total: r.total,
          page: pg,
          filter: s.filter));
    } catch (e) {
      emit(PagedState(
          loading: false, filter: s.filter, error: apiErrorMessage(e)));
    }
  }

  void setFilter(String f) {
    emit(PagedState(filter: f));
    load(page: 1);
  }

  /// Yeni sayim acar; id'yi (ya da hata mesajini) dondurur.
  Future<({String? id, String? error})> create(String warehouseId,
      {String? note}) async {
    try {
      final r = await _repo.createCount(warehouseId, note: note);
      return (id: '${(r['count'] as Map?)?['id'] ?? ''}', error: null);
    } catch (e) {
      return (id: null, error: apiErrorMessage(e));
    }
  }
}

/// Tek kayitli detay durumu (giris belgesi, sayim).
class DocState {
  const DocState(
      {this.loading = true, this.data, this.error, this.busy = false});
  final bool loading;
  final Map<String, dynamic>? data;
  final String? error;
  final bool busy;

  DocState copy({Map<String, dynamic>? data, bool? busy}) => DocState(
      loading: false, data: data ?? this.data, busy: busy ?? this.busy);
}

class ReceiptDetailCubit extends Cubit<DocState> {
  ReceiptDetailCubit(this._repo, this.id) : super(const DocState());
  final StockRepository _repo;
  final String id;

  Future<void> load() async {
    emit(const DocState());
    try {
      emit(DocState(loading: false, data: await _repo.receipt(id)));
    } catch (e) {
      emit(DocState(loading: false, error: apiErrorMessage(e)));
    }
  }

  /// Sessiz yenileme (asagi cekme): mevcut veri ekranda kalir. Hata
  /// mesajini (ya da null) dondurur.
  Future<String?> refresh() async {
    try {
      emit(DocState(loading: false, data: await _repo.receipt(id)));
      return null;
    } catch (e) {
      return apiErrorMessage(e);
    }
  }

  /// Belgeyi ters hareketle iptal eder; hata mesaji ya da null.
  Future<String?> cancel() async {
    emit(state.copy(busy: true));
    try {
      emit(state.copy(data: await _repo.cancelReceipt(id), busy: false));
      return null;
    } catch (e) {
      emit(state.copy(busy: false));
      return apiErrorMessage(e);
    }
  }
}

/// Sayim detayi. Sayilan degerler once yerelde tutulur ([edits]); "Kaydet"
/// ya da "Tamamla" sunucuya yazar.
class CountDetailState extends DocState {
  const CountDetailState(
      {super.loading,
      super.data,
      super.error,
      super.busy,
      this.edits = const {}});

  /// satir id -> (sayilan, neden). sayilan null = sayilmadi.
  final Map<String, ({double? counted, String? reason})> edits;

  List<Map<String, dynamic>> get lines => [
        for (final e in (data?['lines'] as List? ?? const []))
          {
            ...Map<String, dynamic>.from(e as Map),
            if (edits.containsKey('${(e)['id']}')) ...{
              'counted': edits['${e['id']}']!.counted,
              'reason': edits['${e['id']}']!.reason,
            }
          }
      ];

  Map<String, dynamic> get count =>
      Map<String, dynamic>.from(data?['count'] as Map? ?? const {});

  bool get draft => count['status'] == 'draft';
}

class CountDetailCubit extends Cubit<CountDetailState> {
  CountDetailCubit(this._repo, this.id) : super(const CountDetailState());
  final StockRepository _repo;
  final String id;

  Future<void> load() async {
    emit(const CountDetailState());
    try {
      emit(CountDetailState(loading: false, data: await _repo.count(id)));
    } catch (e) {
      emit(CountDetailState(loading: false, error: apiErrorMessage(e)));
    }
  }

  void setCounted(String lineId, double? counted, {String? reason}) {
    final cur = state.edits[lineId];
    emit(CountDetailState(loading: false, data: state.data, edits: {
      ...state.edits,
      lineId: (counted: counted, reason: reason ?? cur?.reason),
    }));
  }

  void _emitData(Map<String, dynamic>? data,
          {bool busy = false, bool keepEdits = false}) =>
      emit(CountDetailState(
          loading: false,
          data: data ?? state.data,
          busy: busy,
          edits: keepEdits ? state.edits : const {}));

  Future<String?> _run(Future<Map<String, dynamic>> Function() op) async {
    _emitData(null, busy: true, keepEdits: true);
    try {
      _emitData(await op());
      return null;
    } catch (e) {
      _emitData(null, keepEdits: true);
      return apiErrorMessage(e);
    }
  }

  List<Map<String, dynamic>> get _payload => [
        for (final e in state.edits.entries)
          {
            'id': e.key,
            'counted': e.value.counted,
            if (e.value.reason != null) 'reason': e.value.reason,
          }
      ];

  /// Yerel degisiklikleri kaydeder.
  Future<String?> save() async => state.edits.isEmpty
      ? null
      : _run(() => _repo.saveCountLines(id, _payload));

  /// Listede olmayan urun/parti satiri ekler (sayilan miktarla).
  Future<String?> addLine(String productId,
          {String? lotNo, String? expiryDate, required double counted}) =>
      _run(() => _repo.saveCountLines(id, [
            ..._payload,
            {
              'product_id': productId,
              if (lotNo != null && lotNo.isNotEmpty) 'lot_no': lotNo,
              if (expiryDate != null) 'expiry_date': expiryDate,
              'counted': counted,
            }
          ]));

  /// Kaydedip stoka isler.
  Future<String?> complete() => _run(() async {
        if (state.edits.isNotEmpty) await _repo.saveCountLines(id, _payload);
        return _repo.completeCount(id);
      });

  Future<String?> cancel() => _run(() => _repo.cancelCount(id));
}

/// SKT'si yaklasan/gecmis stok.
class ExpiringState {
  const ExpiringState(
      {this.loading = true,
      this.items = const [],
      this.expired = 0,
      this.days = 90,
      this.error});
  final bool loading;
  final List<Map<String, dynamic>> items;
  final int expired;
  final int days;
  final String? error;
}

class ExpiringCubit extends Cubit<ExpiringState> {
  ExpiringCubit(this._repo, {this.warehouseId}) : super(const ExpiringState());
  final StockRepository _repo;
  final String? warehouseId;

  Future<void> load({int? days}) async {
    final d = days ?? state.days;
    emit(ExpiringState(days: d, items: state.items));
    try {
      final r = await _repo.expiring(days: d, warehouseId: warehouseId);
      emit(ExpiringState(
          loading: false, items: r.items, expired: r.expired, days: d));
    } catch (e) {
      emit(ExpiringState(loading: false, days: d, error: apiErrorMessage(e)));
    }
  }
}
