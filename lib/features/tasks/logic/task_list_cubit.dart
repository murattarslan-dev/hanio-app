import 'package:bloc/bloc.dart';
import 'package:equatable/equatable.dart';

import '../../../core/network/api_error.dart';
import '../data/task.dart';
import '../data/task_repository.dart';

enum TaskListStatus { loading, loaded, error }

class TaskListState extends Equatable {
  const TaskListState({
    this.status = TaskListStatus.loading,
    this.items = const [],
    this.filter = '',
    this.page = 1,
    this.pageSize = 20,
    this.total = 0,
    this.error,
  });

  final TaskListStatus status;
  final List<Task> items;
  final String filter; // '' | todo | in_progress | done
  final int page;
  final int pageSize;
  final int total;
  final String? error;

  int get totalPages => total <= 0 ? 1 : ((total + pageSize - 1) ~/ pageSize);

  TaskListState copyWith({
    TaskListStatus? status,
    List<Task>? items,
    String? filter,
    int? page,
    int? total,
    String? error,
  }) =>
      TaskListState(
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

class TaskListCubit extends Cubit<TaskListState> {
  TaskListCubit(this._repo) : super(const TaskListState()) {
    load();
  }

  final TaskRepository _repo;

  Future<void> load() async {
    emit(state.copyWith(status: TaskListStatus.loading));
    try {
      final r = await _repo.list(
          status: state.filter, page: state.page, limit: state.pageSize);
      emit(state.copyWith(
          status: TaskListStatus.loaded, items: r.items, total: r.total));
    } catch (e) {
      emit(state.copyWith(
          status: TaskListStatus.error, error: apiErrorMessage(e)));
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
