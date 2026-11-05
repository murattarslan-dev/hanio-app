import 'package:bloc/bloc.dart';
import 'package:equatable/equatable.dart';

import '../../../core/network/api_error.dart';
import '../data/task.dart';
import '../data/task_repository.dart';

enum TaskListStatus { loading, loaded, error }

/// Liste filtresi "gecikmis" (API `overdue=1`).
const taskOverdueFilter = 'overdue';

class TaskListState extends Equatable {
  const TaskListState({
    this.status = TaskListStatus.loading,
    this.items = const [],
    this.filter = '',
    this.page = 1,
    this.pageSize = 20,
    this.total = 0,
    this.busy = const {},
    this.error,
  });

  final TaskListStatus status;
  final List<Task> items;
  final String filter; // '' | todo | in_progress | done | overdue
  final int page;
  final int pageSize;
  final int total;

  /// Durumu degistirilmekte olan gorevler (cift dokunma kilidi).
  final Set<String> busy;
  final String? error;

  int get totalPages => total <= 0 ? 1 : ((total + pageSize - 1) ~/ pageSize);

  TaskListState copyWith({
    TaskListStatus? status,
    List<Task>? items,
    String? filter,
    int? page,
    int? total,
    Set<String>? busy,
    String? error,
  }) =>
      TaskListState(
        status: status ?? this.status,
        items: items ?? this.items,
        filter: filter ?? this.filter,
        page: page ?? this.page,
        pageSize: pageSize,
        total: total ?? this.total,
        busy: busy ?? this.busy,
        error: error,
      );

  @override
  List<Object?> get props =>
      [status, items, filter, page, pageSize, total, busy, error];
}

class TaskListCubit extends Cubit<TaskListState> {
  TaskListCubit(this._repo, {String initialFilter = ''})
      : super(TaskListState(filter: initialFilter)) {
    load();
  }

  final TaskRepository _repo;

  /// [silent]: liste doluyken spinner'a donmeden yeniler.
  Future<void> load({bool silent = false}) async {
    if (!(silent && state.status == TaskListStatus.loaded)) {
      emit(state.copyWith(status: TaskListStatus.loading));
    }
    try {
      final overdue = state.filter == taskOverdueFilter;
      final r = await _repo.list(
          status: overdue ? null : state.filter,
          overdue: overdue,
          page: state.page,
          limit: state.pageSize);
      if (isClosed) return;
      emit(state.copyWith(
          status: TaskListStatus.loaded, items: r.items, total: r.total));
    } catch (e) {
      if (isClosed) return;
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

  /// Listedeki kutu: tamamlandi <-> yapilacak. Hata metni doner.
  Future<String?> toggleDone(Task t) async {
    if (state.busy.contains(t.id)) return null;
    emit(state.copyWith(busy: {...state.busy, t.id}));
    try {
      await _repo.setStatus(t.id, t.status == 'done' ? 'todo' : 'done');
      await load(silent: true);
      return null;
    } catch (e) {
      return apiErrorMessage(e);
    } finally {
      if (!isClosed) {
        emit(state.copyWith(busy: {...state.busy}..remove(t.id)));
      }
    }
  }
}
