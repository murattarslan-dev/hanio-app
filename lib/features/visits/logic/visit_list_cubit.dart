import 'package:bloc/bloc.dart';
import 'package:equatable/equatable.dart';

import '../../../core/network/api_error.dart';
import '../data/visit_repository.dart';

enum VisitListStatus { loading, loaded, error }

class VisitListState extends Equatable {
  const VisitListState({
    this.status = VisitListStatus.loading,
    this.items = const [],
    this.names = const {},
    this.filter = 'all', // all | planned | unplanned | open
    this.error,
  });

  final VisitListStatus status;
  final List<Map<String, dynamic>> items;
  final Map<String, String> names;
  final String filter;
  final String? error;

  List<Map<String, dynamic>> get filtered {
    switch (filter) {
      case 'planned':
        return items.where((v) => v['type'] == 'planned').toList();
      case 'unplanned':
        return items.where((v) => v['type'] == 'unplanned').toList();
      case 'open':
        return items.where((v) => (v['check_out_at'] ?? '').toString().isEmpty).toList();
      default:
        return items;
    }
  }

  VisitListState copyWith({
    VisitListStatus? status,
    List<Map<String, dynamic>>? items,
    Map<String, String>? names,
    String? filter,
    String? error,
  }) =>
      VisitListState(
        status: status ?? this.status,
        items: items ?? this.items,
        names: names ?? this.names,
        filter: filter ?? this.filter,
        error: error,
      );

  @override
  List<Object?> get props => [status, items, names, filter, error];
}

class VisitListCubit extends Cubit<VisitListState> {
  VisitListCubit(this._repo) : super(const VisitListState()) {
    load();
  }

  final VisitRepository _repo;

  Future<void> load() async {
    emit(state.copyWith(status: VisitListStatus.loading));
    try {
      final items = await _repo.list();
      Map<String, String> names = state.names;
      if (names.isEmpty) {
        try {
          names = await _repo.partnerNames();
        } catch (_) {}
      }
      emit(state.copyWith(status: VisitListStatus.loaded, items: items, names: names));
    } catch (e) {
      emit(state.copyWith(status: VisitListStatus.error, error: apiErrorMessage(e)));
    }
  }

  void setFilter(String f) => emit(state.copyWith(filter: f));
}
