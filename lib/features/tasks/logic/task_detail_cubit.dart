import 'package:bloc/bloc.dart';
import 'package:equatable/equatable.dart';
import 'package:image_picker/image_picker.dart';

import '../../../core/network/api_error.dart';
import '../data/task_repository.dart';

enum TaskDetailStatus { loading, loaded, error }

class TaskDetailState extends Equatable {
  const TaskDetailState(
      {this.status = TaskDetailStatus.loading,
      this.data = const {},
      this.error});

  final TaskDetailStatus status;
  final Map<String, dynamic> data; // {task, comments, attachments}
  final String? error;

  Map<String, dynamic> get task =>
      (data['task'] as Map?)?.cast<String, dynamic>() ?? const {};
  List<Map<String, dynamic>> get comments =>
      ((data['comments'] as List?) ?? const [])
          .map((e) => Map<String, dynamic>.from(e as Map))
          .toList();
  List<Map<String, dynamic>> get attachments =>
      ((data['attachments'] as List?) ?? const [])
          .map((e) => Map<String, dynamic>.from(e as Map))
          .toList();

  @override
  List<Object?> get props => [status, data, error];
}

class TaskDetailCubit extends Cubit<TaskDetailState> {
  TaskDetailCubit(this._repo, this.id) : super(const TaskDetailState()) {
    load();
  }

  final TaskRepository _repo;
  final String id;

  /// [silent]: veri varken ekran spinner'a donmez (aksiyon sonrasi yenileme;
  /// kaydirma konumu korunur). Sessiz yenileme hatasi mevcut veriyi silmez.
  Future<void> load({bool silent = false}) async {
    final keep = silent && state.status == TaskDetailStatus.loaded;
    if (!keep) emit(const TaskDetailState(status: TaskDetailStatus.loading));
    try {
      final data = await _repo.detail(id);
      if (isClosed) return;
      emit(TaskDetailState(status: TaskDetailStatus.loaded, data: data));
    } catch (e) {
      if (isClosed || keep) return;
      emit(TaskDetailState(
          status: TaskDetailStatus.error, error: apiErrorMessage(e)));
    }
  }

  Future<String?> changeStatus(String status) async {
    try {
      await _repo.setStatus(id, status);
      await load(silent: true);
      return null;
    } catch (e) {
      return apiErrorMessage(e);
    }
  }

  Future<String?> addComment(String body) async {
    try {
      await _repo.addComment(id, body);
      await load(silent: true);
      return null;
    } catch (e) {
      return apiErrorMessage(e);
    }
  }

  Future<String?> addMedia(XFile file) async {
    try {
      await _repo.addMedia(id, file);
      await load(silent: true);
      return null;
    } catch (e) {
      return apiErrorMessage(e);
    }
  }

  /// Gorev ekini siler; basarida liste sessizce yenilenir. Hata metni ya da null.
  Future<String?> removeAttachment(String attachmentId) async {
    try {
      await _repo.deleteAttachment(id, attachmentId);
      await load(silent: true);
      return null;
    } catch (e) {
      return apiErrorMessage(e);
    }
  }

  Future<String?> remove() async {
    try {
      await _repo.delete(id);
      return null;
    } catch (e) {
      return apiErrorMessage(e);
    }
  }
}

/// Ek silinebilir mi (API kurali): owner her eki, digerleri yalniz kendi
/// yukledigini. Yukleyeni bilinmeyen (eski) ekleri yalniz owner siler.
bool canDeleteTaskAttachment(Map<String, dynamic> attachment,
    {required String userId, required String role}) {
  if (role == 'owner') return true;
  final by = (attachment['uploaded_by'] ?? '').toString();
  return by.isNotEmpty && userId.isNotEmpty && by == userId;
}
