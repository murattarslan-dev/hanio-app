import 'package:bloc/bloc.dart';
import 'package:equatable/equatable.dart';

import '../../../core/network/api_error.dart';
import '../data/warehouse_repository.dart';

enum WarehouseListStatus { loading, loaded, error }

class WarehouseListState extends Equatable {
  const WarehouseListState({
    this.status = WarehouseListStatus.loading,
    this.items = const [],
    this.filter = '', // '' | main | vehicle | store
    this.error,
  });

  final WarehouseListStatus status;
  final List<Map<String, dynamic>> items;
  final String filter;
  final String? error;

  @override
  List<Object?> get props => [status, items, filter, error];
}

class WarehouseListCubit extends Cubit<WarehouseListState> {
  WarehouseListCubit(this._repo) : super(const WarehouseListState()) {
    load();
  }

  final WarehouseRepository _repo;

  Future<void> load() async {
    emit(WarehouseListState(status: WarehouseListStatus.loading, filter: state.filter));
    try {
      final items = await _repo.list(type: state.filter);
      emit(WarehouseListState(status: WarehouseListStatus.loaded, items: items, filter: state.filter));
    } catch (e) {
      emit(WarehouseListState(
          status: WarehouseListStatus.error, filter: state.filter, error: apiErrorMessage(e)));
    }
  }

  void setFilter(String f) {
    emit(WarehouseListState(status: WarehouseListStatus.loading, filter: f));
    load();
  }
}
