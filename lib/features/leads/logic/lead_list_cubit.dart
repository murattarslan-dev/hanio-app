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
    this.error,
  });

  final LeadListStatus status;
  final List<Map<String, dynamic>> items;
  final String filter; // '' = tumu, aksi halde durum
  final String query;
  final String? error;

  LeadListState copyWith({
    LeadListStatus? status,
    List<Map<String, dynamic>>? items,
    String? filter,
    String? query,
    String? error,
  }) =>
      LeadListState(
        status: status ?? this.status,
        items: items ?? this.items,
        filter: filter ?? this.filter,
        query: query ?? this.query,
        error: error,
      );

  @override
  List<Object?> get props => [status, items, filter, query, error];
}

class LeadListCubit extends Cubit<LeadListState> {
  LeadListCubit(this._repo) : super(const LeadListState()) {
    load();
  }

  final LeadRepository _repo;

  Future<void> load() async {
    emit(state.copyWith(status: LeadListStatus.loading));
    try {
      final items = await _repo.list(
        q: state.query,
        status: state.filter,
      );
      emit(state.copyWith(status: LeadListStatus.loaded, items: items));
    } catch (e) {
      emit(state.copyWith(status: LeadListStatus.error, error: apiErrorMessage(e)));
    }
  }

  void setFilter(String filter) {
    emit(state.copyWith(filter: filter));
    load();
  }

  void search(String q) {
    emit(state.copyWith(query: q));
    load();
  }
}
