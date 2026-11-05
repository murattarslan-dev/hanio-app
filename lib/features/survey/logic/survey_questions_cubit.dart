import 'package:bloc/bloc.dart';
import 'package:equatable/equatable.dart';

import '../../../core/network/api_error.dart';
import '../data/survey_repository.dart';

enum SurveyQStatus { loading, loaded, error }

class SurveyQState extends Equatable {
  const SurveyQState({
    this.status = SurveyQStatus.loading,
    this.items = const [],
    this.error,
  });

  final SurveyQStatus status;
  final List<Map<String, dynamic>> items;
  final String? error;

  @override
  List<Object?> get props => [status, items, error];
}

class SurveyQuestionsCubit extends Cubit<SurveyQState> {
  SurveyQuestionsCubit(this._repo) : super(const SurveyQState()) {
    load();
  }

  final SurveyRepository _repo;

  /// [silent]: liste doluyken spinner'a donmeden yeniler.
  Future<void> load({bool silent = false}) async {
    final keep = silent && state.status == SurveyQStatus.loaded;
    if (!keep) emit(const SurveyQState(status: SurveyQStatus.loading));
    try {
      final items = await _repo.questions(all: true);
      if (isClosed) return;
      emit(SurveyQState(status: SurveyQStatus.loaded, items: items));
    } catch (e) {
      if (isClosed || keep) return;
      emit(
          SurveyQState(status: SurveyQStatus.error, error: apiErrorMessage(e)));
    }
  }

  Future<String?> save(Map<String, dynamic> body, {String? id}) async {
    try {
      if (id == null) {
        await _repo.createQuestion(body);
      } else {
        await _repo.updateQuestion(id, body);
      }
      await load(silent: true);
      return null;
    } catch (e) {
      return apiErrorMessage(e);
    }
  }

  Future<String?> remove(String id) async {
    try {
      await _repo.deleteQuestion(id);
      await load(silent: true);
      return null;
    } catch (e) {
      return apiErrorMessage(e);
    }
  }
}
