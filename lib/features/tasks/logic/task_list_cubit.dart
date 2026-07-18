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
    this.error,
  });

  final TaskListStatus status;
  final List<Task> items;
  final String filter; // '' | todo | in_progress | done
  final String? error;

  @override
  List<Object?> get props => [status, items, filter, error];
}

class TaskListCubit extends Cubit<TaskListState> {
  TaskListCubit(this._repo) : super(const TaskListState()) {
    load();
  }

  final TaskRepository _repo;

  Future<void> load() async {
    emit(TaskListState(status: TaskListStatus.loading, filter: state.filter));
    try {
      final items = await _repo.list(status: state.filter);
      emit(TaskListState(status: TaskListStatus.loaded, items: items, filter: state.filter));
    } catch (e) {
      emit(TaskListState(
          status: TaskListStatus.error, filter: state.filter, error: apiErrorMessage(e)));
    }
  }

  void setFilter(String f) {
    emit(TaskListState(status: TaskListStatus.loading, filter: f));
    load();
  }
}
