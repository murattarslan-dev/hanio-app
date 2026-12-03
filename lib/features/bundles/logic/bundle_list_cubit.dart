import 'package:bloc/bloc.dart';
import 'package:equatable/equatable.dart';

import '../../../core/network/api_error.dart';
import '../data/bundle_pricing.dart';
import '../data/bundle_repository.dart';

enum BundleListStatus { loading, loaded, error }

class BundleListState extends Equatable {
  const BundleListState({
    this.status = BundleListStatus.loading,
    this.items = const [],
    this.q = '',
    this.page = 1,
    this.pageSize = 20,
    this.total = 0,
    this.fx = const FxTable.empty(),
    this.error,
  });

  final BundleListStatus status;
  final List<Map<String, dynamic>> items;
  final String q;
  final int page;
  final int pageSize;
  final int total;
  final FxTable fx;
  final String? error;

  int get totalPages => total <= 0 ? 1 : ((total + pageSize - 1) ~/ pageSize);

  BundleListState copyWith({
    BundleListStatus? status,
    List<Map<String, dynamic>>? items,
    String? q,
    int? page,
    int? total,
    FxTable? fx,
    String? error,
  }) =>
      BundleListState(
        status: status ?? this.status,
        items: items ?? this.items,
        q: q ?? this.q,
        page: page ?? this.page,
        pageSize: pageSize,
        total: total ?? this.total,
        fx: fx ?? this.fx,
        error: error,
      );

  // fx.error da durumdur: yoksa basarisiz kur (toTry bos) bos tabloyla esit
  // sayilip yayinlanmaz ve yenilemede kurlar yeniden istenmez.
  @override
  List<Object?> get props =>
      [status, items, q, page, pageSize, total, fx.toTry, fx.error, error];
}

class BundleListCubit extends Cubit<BundleListState> {
  BundleListCubit(this._repo) : super(const BundleListState()) {
    _loadRates();
    load();
  }

  final BundleRepository _repo;

  Future<void> _loadRates() async {
    final fx = await _repo.rates();
    if (!isClosed) emit(state.copyWith(fx: fx));
  }

  /// [q] verilirse arama degisir ve ilk sayfaya donulur. [silent]: veri varken
  /// yukleme durumuna gecilmez (geri donus, asagi cekip yenileme).
  Future<void> load([String? q, bool silent = false]) async {
    // Kur hatasi kalici olmasin: yenilemede kurlar da yeniden istenir.
    if (state.fx.error != null) _loadRates();
    final query = q ?? state.q;
    final page = q != null ? 1 : state.page;
    final keep = silent && state.status == BundleListStatus.loaded;
    emit(state.copyWith(
        status: keep ? state.status : BundleListStatus.loading,
        q: query,
        page: page));
    try {
      final r =
          await _repo.listPaged(q: query, page: page, limit: state.pageSize);
      if (!isClosed) {
        emit(state.copyWith(
            status: BundleListStatus.loaded, items: r.items, total: r.total));
      }
    } catch (e) {
      if (!isClosed) {
        emit(state.copyWith(
            status: BundleListStatus.error, error: apiErrorMessage(e)));
      }
    }
  }

  Future<void> refresh() => load(null, true);

  void setPage(int p) {
    if (p < 1 || p > state.totalPages || p == state.page) return;
    emit(state.copyWith(page: p));
    load();
  }
}
