import 'package:bloc/bloc.dart';
import 'package:equatable/equatable.dart';

import '../../../core/network/api_error.dart';
import '../../../core/utils/format.dart';
import '../data/partner_insights.dart';
import '../data/partner_repository.dart';

enum PartnerListStatus { loading, loaded, error }

class PartnerListState extends Equatable {
  const PartnerListState({
    this.status = PartnerListStatus.loading,
    this.items = const [],
    this.filter = 'all', // all | customer | supplier | debtor
    this.counts = PartnerFilterCounts.empty,
    this.q = '',
    this.page = 1,
    this.pageSize = 20,
    this.total = 0,
    this.error,
  });

  final PartnerListStatus status;
  final List<Map<String, dynamic>> items;
  final String filter;

  /// Filtre ciplerinde gosterilen sayaclar.
  final PartnerFilterCounts counts;
  final String q;
  final int page;
  final int pageSize;
  final int total;
  final String? error;

  /// Vadesi gecmis toplam (TRY). API her kayitta `overdue_amount` doner;
  /// gecikme yoksa alan yoktur -> 0.
  static double overdueAmount(Map<String, dynamic> m) =>
      parseNum(m['overdue_amount']) ?? 0;

  /// "Borçlu" rozeti: vadesi gecmis, odenmemis taksiti olan partner.
  bool isOverdue(Map<String, dynamic> m) => overdueAmount(m) > 0;

  int get totalPages => total <= 0 ? 1 : ((total + pageSize - 1) ~/ pageSize);

  PartnerListState copyWith({
    PartnerListStatus? status,
    List<Map<String, dynamic>>? items,
    String? filter,
    PartnerFilterCounts? counts,
    String? q,
    int? page,
    int? total,
    String? error,
  }) =>
      PartnerListState(
        status: status ?? this.status,
        items: items ?? this.items,
        filter: filter ?? this.filter,
        counts: counts ?? this.counts,
        q: q ?? this.q,
        page: page ?? this.page,
        pageSize: pageSize,
        total: total ?? this.total,
        error: error,
      );

  @override
  List<Object?> get props =>
      [status, items, filter, counts, q, page, pageSize, total, error];
}

class PartnerListCubit extends Cubit<PartnerListState> {
  PartnerListCubit(this._repo) : super(const PartnerListState()) {
    load();
  }

  final PartnerRepository _repo;

  /// [silent]: aksiyon/geri donus sonrasi yenileme; veri varken mevcut liste
  /// korunur (yukleme durumuna gecilmez).
  Future<void> load({bool silent = false}) async {
    if (!(silent && state.status == PartnerListStatus.loaded)) {
      emit(state.copyWith(status: PartnerListStatus.loading));
    }
    try {
      // "debtor" bir rol degil, API'nin overdue=true filtresidir.
      final debtor = state.filter == 'debtor';
      final r = await _repo.listPaged(
        q: state.q,
        role: state.filter == 'all' || debtor ? null : state.filter,
        overdue: debtor,
        page: state.page,
        limit: state.pageSize,
      );
      emit(state.copyWith(
          status: PartnerListStatus.loaded, items: r.items, total: r.total));
    } catch (e) {
      emit(state.copyWith(
          status: PartnerListStatus.error, error: apiErrorMessage(e)));
      return;
    }

    // Cip sayaclari listeyi bloklamaz ve basarisiz olursa listeyi bozmaz:
    // eski sayaclarla devam edilir.
    try {
      final counts = await _repo.filterCounts(q: state.q);
      if (!isClosed) emit(state.copyWith(counts: counts));
    } catch (_) {
      // sayaclar guncellenemedi — liste yine de gecerli
    }
  }

  void setFilter(String f) {
    if (f == state.filter) return;
    emit(state.copyWith(filter: f, page: 1));
    load();
  }

  void search(String q) {
    emit(state.copyWith(q: q, page: 1));
    load();
  }

  /// Arama ve filtreyi temizler ("Sonuç yok" durumundaki eylem).
  void clearFilters() {
    emit(state.copyWith(q: '', filter: 'all', page: 1));
    load();
  }

  void setPage(int p) {
    if (p < 1 || p > state.totalPages || p == state.page) return;
    emit(state.copyWith(page: p));
    load();
  }
}
