import 'package:bloc/bloc.dart';
import 'package:equatable/equatable.dart';

import '../../../core/network/api_error.dart';
import '../data/partner_repository.dart';

enum PartnerListStatus { loading, loaded, error }

class PartnerListState extends Equatable {
  const PartnerListState({
    this.status = PartnerListStatus.loading,
    this.items = const [],
    this.filter = 'all', // all | customer | supplier
    this.q = '',
    this.page = 1,
    this.pageSize = 20,
    this.total = 0,
    this.error,
  });

  final PartnerListStatus status;
  final List<Map<String, dynamic>> items;
  final String filter;
  final String q;
  final int page;
  final int pageSize;
  final int total;
  final String? error;

  int get totalPages => total <= 0 ? 1 : ((total + pageSize - 1) ~/ pageSize);

  PartnerListState copyWith({
    PartnerListStatus? status,
    List<Map<String, dynamic>>? items,
    String? filter,
    String? q,
    int? page,
    int? total,
    String? error,
  }) =>
      PartnerListState(
        status: status ?? this.status,
        items: items ?? this.items,
        filter: filter ?? this.filter,
        q: q ?? this.q,
        page: page ?? this.page,
        pageSize: pageSize,
        total: total ?? this.total,
        error: error,
      );

  @override
  List<Object?> get props => [status, items, filter, q, page, pageSize, total, error];
}

class PartnerListCubit extends Cubit<PartnerListState> {
  PartnerListCubit(this._repo) : super(const PartnerListState()) {
    load();
  }

  final PartnerRepository _repo;

  Future<void> load() async {
    emit(state.copyWith(status: PartnerListStatus.loading));
    try {
      final r = await _repo.listPaged(
        q: state.q,
        role: state.filter == 'all' ? null : state.filter,
        page: state.page,
        limit: state.pageSize,
      );
      emit(state.copyWith(status: PartnerListStatus.loaded, items: r.items, total: r.total));
    } catch (e) {
      emit(state.copyWith(status: PartnerListStatus.error, error: apiErrorMessage(e)));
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
