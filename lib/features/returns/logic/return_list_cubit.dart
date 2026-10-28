import 'package:bloc/bloc.dart';
import 'package:equatable/equatable.dart';

import '../../../core/network/api_error.dart';
import '../data/return_repository.dart';

enum ReturnListStatus { loading, loaded, error }

class ReturnListState extends Equatable {
  const ReturnListState({
    this.status = ReturnListStatus.loading,
    this.items = const [],
    this.names = const {},
    this.filter = '',
    this.page = 1,
    this.pageSize = 20,
    this.total = 0,
    this.error,
  });

  final ReturnListStatus status;
  final List<Map<String, dynamic>> items;
  final Map<String, String> names; // musteri id -> ad
  /// '' | return (satis iadesi) | exchange | purchase (alis iadesi) | cancelled
  final String filter;
  final int page;
  final int pageSize;
  final int total;
  final String? error;

  ReturnListState copyWith({
    ReturnListStatus? status,
    List<Map<String, dynamic>>? items,
    Map<String, String>? names,
    String? filter,
    int? page,
    int? total,
    String? error,
  }) =>
      ReturnListState(
        status: status ?? this.status,
        items: items ?? this.items,
        names: names ?? this.names,
        filter: filter ?? this.filter,
        page: page ?? this.page,
        pageSize: pageSize,
        total: total ?? this.total,
        error: error,
      );

  @override
  List<Object?> get props => [status, items, names, filter, page, total, error];
}

class ReturnListCubit extends Cubit<ReturnListState> {
  ReturnListCubit(this._repo) : super(const ReturnListState());

  final ReturnRepository _repo;

  Future<void> load({int? page}) async {
    final p = page ?? state.page;
    emit(state.copyWith(status: ReturnListStatus.loading, page: p));
    try {
      final f = state.filter;
      final res = await _repo.list(
        kind: switch (f) {
          'return' || 'purchase' => 'return',
          'exchange' => 'exchange',
          _ => ''
        },
        direction: switch (f) {
          'return' || 'exchange' => 'sale',
          'purchase' => 'purchase',
          _ => ''
        },
        status: f == 'cancelled' ? 'cancelled' : (f.isEmpty ? '' : 'active'),
        page: p,
        limit: state.pageSize,
      );
      final names =
          state.names.isEmpty ? await _repo.partnerNames() : state.names;
      emit(state.copyWith(
          status: ReturnListStatus.loaded,
          items: res.items,
          total: res.total,
          names: names));
    } catch (e) {
      emit(state.copyWith(
          status: ReturnListStatus.error, error: apiErrorMessage(e)));
    }
  }

  void setFilter(String filter) {
    if (filter == state.filter) return;
    emit(state.copyWith(filter: filter));
    load(page: 1);
  }
}
