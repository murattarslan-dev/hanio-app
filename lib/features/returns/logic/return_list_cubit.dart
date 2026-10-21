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
    this.kind = '',
    this.page = 1,
    this.pageSize = 20,
    this.total = 0,
    this.error,
  });

  final ReturnListStatus status;
  final List<Map<String, dynamic>> items;
  final Map<String, String> names; // musteri id -> ad
  final String kind; // '' | return | exchange
  final int page;
  final int pageSize;
  final int total;
  final String? error;

  ReturnListState copyWith({
    ReturnListStatus? status,
    List<Map<String, dynamic>>? items,
    Map<String, String>? names,
    String? kind,
    int? page,
    int? total,
    String? error,
  }) =>
      ReturnListState(
        status: status ?? this.status,
        items: items ?? this.items,
        names: names ?? this.names,
        kind: kind ?? this.kind,
        page: page ?? this.page,
        pageSize: pageSize,
        total: total ?? this.total,
        error: error,
      );

  @override
  List<Object?> get props => [status, items, names, kind, page, total, error];
}

class ReturnListCubit extends Cubit<ReturnListState> {
  ReturnListCubit(this._repo) : super(const ReturnListState());

  final ReturnRepository _repo;

  Future<void> load({int? page}) async {
    final p = page ?? state.page;
    emit(state.copyWith(status: ReturnListStatus.loading, page: p));
    try {
      final res = await _repo.list(kind: state.kind, page: p, limit: state.pageSize);
      final names = state.names.isEmpty ? await _repo.partnerNames() : state.names;
      emit(state.copyWith(status: ReturnListStatus.loaded, items: res.items, total: res.total, names: names));
    } catch (e) {
      emit(state.copyWith(status: ReturnListStatus.error, error: apiErrorMessage(e)));
    }
  }

  void setKind(String kind) {
    if (kind == state.kind) return;
    emit(state.copyWith(kind: kind));
    load(page: 1);
  }
}
