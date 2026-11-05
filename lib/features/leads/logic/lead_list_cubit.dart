import 'package:bloc/bloc.dart';
import 'package:equatable/equatable.dart';

import '../../../core/network/api_error.dart';
import '../data/lead_repository.dart';

enum LeadListStatus { loading, loaded, error }

class LeadListState extends Equatable {
  const LeadListState({
    this.status = LeadListStatus.loading,
    this.items = const [],
    this.filter = '',
    this.query = '',
    this.page = 1,
    this.pageSize = 20,
    this.total = 0,
    this.error,
  });

  final LeadListStatus status;
  final List<Map<String, dynamic>> items;
  final String filter;
  final String query;
  final int page;
  final int pageSize;
  final int total;
  final String? error;

  int get totalPages => total <= 0 ? 1 : ((total + pageSize - 1) ~/ pageSize);

  LeadListState copyWith({
    LeadListStatus? status,
    List<Map<String, dynamic>>? items,
    String? filter,
    String? query,
    int? page,
    int? total,
    String? error,
  }) =>
      LeadListState(
        status: status ?? this.status,
        items: items ?? this.items,
        filter: filter ?? this.filter,
        query: query ?? this.query,
        page: page ?? this.page,
        pageSize: pageSize,
        total: total ?? this.total,
        error: error,
      );

  @override
  List<Object?> get props =>
      [status, items, filter, query, page, pageSize, total, error];
}

class LeadListCubit extends Cubit<LeadListState> {
  LeadListCubit(this._repo) : super(const LeadListState()) {
    load();
  }

  final LeadRepository _repo;

  /// [silent]: liste doluyken spinner'a donmeden yeniler.
  Future<void> load({bool silent = false}) async {
    if (!(silent && state.status == LeadListStatus.loaded)) {
      emit(state.copyWith(status: LeadListStatus.loading));
    }
    try {
      final r = await _repo.list(
          q: state.query,
          status: state.filter,
          page: state.page,
          limit: state.pageSize);
      if (isClosed) return;
      emit(state.copyWith(
          status: LeadListStatus.loaded, items: r.items, total: r.total));
    } catch (e) {
      if (isClosed) return;
      emit(state.copyWith(
          status: LeadListStatus.error, error: apiErrorMessage(e)));
    }
  }

  void setFilter(String filter) {
    emit(state.copyWith(filter: filter, page: 1));
    load();
  }

  void search(String q) {
    emit(state.copyWith(query: q, page: 1));
    load();
  }

  /// Arama + durum filtresi aktif mi (bos durum / sonuc yok ayrimi).
  bool get hasFilter => state.filter.isNotEmpty || state.query.isNotEmpty;

  void clearFilters() {
    emit(state.copyWith(filter: '', query: '', page: 1));
    load();
  }

  void setPage(int p) {
    if (p < 1 || p > state.totalPages || p == state.page) return;
    emit(state.copyWith(page: p));
    load();
  }
}
