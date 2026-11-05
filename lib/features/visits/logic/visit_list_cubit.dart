import 'package:bloc/bloc.dart';
import 'package:equatable/equatable.dart';

import '../../../core/network/api_error.dart';
import '../data/visit_repository.dart';
import 'visit_rules.dart';

enum VisitListStatus { loading, loaded, error }

class VisitListState extends Equatable {
  const VisitListState({
    this.status = VisitListStatus.loading,
    this.items = const [],
    this.names = const {},
    this.filter = 'all', // all | planned | unplanned | open
    this.query = '',
    this.page = 1,
    this.pageSize = 20,
    this.total = 0,
    this.error,
  });

  final VisitListStatus status;
  final List<Map<String, dynamic>> items;
  final Map<String, String> names;
  final String filter;
  final String query;
  final int page;
  final int pageSize;
  final int total;
  final String? error;

  int get totalPages => total <= 0 ? 1 : ((total + pageSize - 1) ~/ pageSize);

  VisitListState copyWith({
    VisitListStatus? status,
    List<Map<String, dynamic>>? items,
    Map<String, String>? names,
    String? filter,
    String? query,
    int? page,
    int? total,
    String? error,
  }) =>
      VisitListState(
        status: status ?? this.status,
        items: items ?? this.items,
        names: names ?? this.names,
        filter: filter ?? this.filter,
        query: query ?? this.query,
        page: page ?? this.page,
        pageSize: pageSize,
        total: total ?? this.total,
        error: error,
      );

  @override
  List<Object?> get props =>
      [status, items, names, filter, query, page, pageSize, total, error];
}

class VisitListCubit extends Cubit<VisitListState> {
  VisitListCubit(this._repo) : super(const VisitListState()) {
    load();
  }

  final VisitRepository _repo;

  /// [silent]: liste doluyken spinner'a donmeden yeniler.
  Future<void> load({bool silent = false}) async {
    if (!(silent && state.status == VisitListStatus.loaded)) {
      emit(state.copyWith(status: VisitListStatus.loading));
    }
    try {
      final f = state.filter;
      final r = await _repo.list(
        type: (f == 'planned' || f == 'unplanned') ? f : null,
        open: f == 'open',
        q: state.query,
        page: state.page,
        limit: state.pageSize,
      );
      final names = await _repo.partnerNames(
          r.items.map((m) => (m['customer_id'] ?? '').toString()),
          known: visitNamesFromRows(r.items, state.names));
      if (isClosed) return;
      emit(state.copyWith(
          status: VisitListStatus.loaded,
          items: r.items,
          total: r.total,
          names: names));
    } catch (e) {
      if (isClosed) return;
      emit(state.copyWith(
          status: VisitListStatus.error, error: apiErrorMessage(e)));
    }
  }

  void setFilter(String f) {
    if (f == state.filter) return;
    emit(state.copyWith(filter: f, page: 1));
    load();
  }

  bool get hasFilter => state.filter != 'all' || state.query.isNotEmpty;

  void search(String q) {
    final t = q.trim();
    if (t == state.query) return;
    emit(state.copyWith(query: t, page: 1));
    load();
  }

  void clearFilters() {
    emit(state.copyWith(filter: 'all', query: '', page: 1));
    load();
  }

  void setPage(int p) {
    if (p < 1 || p > state.totalPages || p == state.page) return;
    emit(state.copyWith(page: p));
    load();
  }
}
