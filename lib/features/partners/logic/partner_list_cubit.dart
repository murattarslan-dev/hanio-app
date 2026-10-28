import 'package:bloc/bloc.dart';
import 'package:equatable/equatable.dart';

import '../../../core/network/api_error.dart';
import '../data/partner_insights.dart';
import '../data/partner_repository.dart';

enum PartnerListStatus { loading, loaded, error }

class PartnerListState extends Equatable {
  const PartnerListState({
    this.status = PartnerListStatus.loading,
    this.items = const [],
    this.filter = 'all', // all | customer | supplier | debtor
    this.counts = PartnerFilterCounts.empty,
    this.overdueIds = const {},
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

  /// Vadesi gecmis odemesi olan partnerlerin id'leri ("Borçlu" rozeti).
  final Set<String> overdueIds;
  final String q;

  bool isOverdue(Map<String, dynamic> m) =>
      overdueIds.contains((m['id'] ?? '').toString());
  final int page;
  final int pageSize;
  final int total;
  final String? error;

  int get totalPages => total <= 0 ? 1 : ((total + pageSize - 1) ~/ pageSize);

  PartnerListState copyWith({
    PartnerListStatus? status,
    List<Map<String, dynamic>>? items,
    String? filter,
    PartnerFilterCounts? counts,
    Set<String>? overdueIds,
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
        overdueIds: overdueIds ?? this.overdueIds,
        q: q ?? this.q,
        page: page ?? this.page,
        pageSize: pageSize,
        total: total ?? this.total,
        error: error,
      );

  @override
  List<Object?> get props => [
        status,
        items,
        filter,
        counts,
        overdueIds,
        q,
        page,
        pageSize,
        total,
        error
      ];
}

class PartnerListCubit extends Cubit<PartnerListState> {
  PartnerListCubit(this._repo) : super(const PartnerListState()) {
    load();
  }

  final PartnerRepository _repo;

  Future<void> load() async {
    emit(state.copyWith(status: PartnerListStatus.loading));

    // Vadesi gecmis partner id'leri: hem "Borçlu" rozeti hem de ayni adli
    // filtre bunu kullanir. Filtre "debtor" degilse listeyi bekletmemek icin
    // SONRA cekilir (rozetler bir tik gec gorunur). Alinamazsa liste yine de
    // gosterilir, sadece rozet cikmaz.
    var overdue = state.overdueIds;
    final needsOverdueFirst = state.filter == 'debtor';
    if (needsOverdueFirst) {
      try {
        overdue = await _repo.overduePartnerIds();
      } catch (e) {
        emit(state.copyWith(
            status: PartnerListStatus.error, error: apiErrorMessage(e)));
        return;
      }
    }

    try {
      final r = await _repo.listPaged(
        q: state.q,
        role: state.filter == 'all' ? null : state.filter,
        page: state.page,
        limit: state.pageSize,
        overdueIds: overdue,
      );
      emit(state.copyWith(
          status: PartnerListStatus.loaded,
          items: r.items,
          total: r.total,
          overdueIds: overdue));
    } catch (e) {
      emit(state.copyWith(
          status: PartnerListStatus.error, error: apiErrorMessage(e)));
      return;
    }

    if (!needsOverdueFirst) {
      try {
        overdue = await _repo.overduePartnerIds();
        if (!isClosed) emit(state.copyWith(overdueIds: overdue));
      } catch (_) {
        // gecikme bilgisi alinamadi — rozetler cizilmez
      }
    }

    // Cip sayaclari listeyi bloklamaz ve basarisiz olursa listeyi bozmaz:
    // eski sayaclarla devam edilir.
    try {
      final counts = await _repo.filterCounts(q: state.q, overdueIds: overdue);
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

  void setPage(int p) {
    if (p < 1 || p > state.totalPages || p == state.page) return;
    emit(state.copyWith(page: p));
    load();
  }
}
