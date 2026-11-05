import 'package:bloc/bloc.dart';
import 'package:equatable/equatable.dart';

import '../../../core/network/api_error.dart';
import '../data/warehouse_repository.dart';

enum WarehouseListStatus { loading, loaded, error }

class WarehouseListState extends Equatable {
  const WarehouseListState({
    this.status = WarehouseListStatus.loading,
    this.items = const [],
    this.filter = '', // '' | main | vehicle | store | inactive
    this.page = 1,
    this.pageSize = 20,
    this.total = 0,
    this.error,
  });

  final WarehouseListStatus status;
  final List<Map<String, dynamic>> items;
  final String filter;
  final int page;
  final int pageSize;
  final int total;
  final String? error;

  int get totalPages => total <= 0 ? 1 : ((total + pageSize - 1) ~/ pageSize);

  WarehouseListState copyWith({
    WarehouseListStatus? status,
    List<Map<String, dynamic>>? items,
    String? filter,
    int? page,
    int? total,
    String? error,
  }) =>
      WarehouseListState(
        status: status ?? this.status,
        items: items ?? this.items,
        filter: filter ?? this.filter,
        page: page ?? this.page,
        pageSize: pageSize,
        total: total ?? this.total,
        error: error,
      );

  @override
  List<Object?> get props =>
      [status, items, filter, page, pageSize, total, error];
}

/// Liste filtresinde yalniz pasif depolar.
const inactiveFilter = 'inactive';

class WarehouseListCubit extends Cubit<WarehouseListState> {
  WarehouseListCubit(this._repo) : super(const WarehouseListState()) {
    load();
  }

  final WarehouseRepository _repo;

  Future<void> load() async {
    emit(state.copyWith(status: WarehouseListStatus.loading));
    try {
      final inactive = state.filter == inactiveFilter;
      final r = await _repo.list(
          type: inactive ? null : state.filter,
          active: inactive ? false : null,
          page: state.page,
          limit: state.pageSize);
      emit(state.copyWith(
          status: WarehouseListStatus.loaded, items: r.items, total: r.total));
    } catch (e) {
      emit(state.copyWith(
          status: WarehouseListStatus.error, error: apiErrorMessage(e)));
    }
  }

  void setFilter(String f) {
    if (f == state.filter) return;
    emit(state.copyWith(filter: f, page: 1));
    load();
  }

  void setPage(int p) {
    if (p < 1 || p > state.totalPages || p == state.page) return;
    emit(state.copyWith(page: p));
    load();
  }
}
