import 'package:bloc/bloc.dart';
import 'package:equatable/equatable.dart';

import '../../../core/network/api_error.dart';
import '../data/visit_repository.dart';

enum VisitDetailStatus { loading, loaded, error }

class VisitDetailState extends Equatable {
  const VisitDetailState({
    this.status = VisitDetailStatus.loading,
    this.visit = const {},
    this.names = const {},
    this.error,
  });

  final VisitDetailStatus status;
  final Map<String, dynamic> visit;
  final Map<String, String> names;
  final String? error;

  @override
  List<Object?> get props => [status, visit, names, error];
}

class VisitDetailCubit extends Cubit<VisitDetailState> {
  VisitDetailCubit(this._repo, this.id) : super(const VisitDetailState()) {
    load();
  }

  final VisitRepository _repo;
  final String id;

  Future<void> load() async {
    emit(const VisitDetailState(status: VisitDetailStatus.loading));
    try {
      final visit = await _repo.detail(id);
      Map<String, String> names = const {};
      try {
        names = await _repo.partnerNames();
      } catch (_) {}
      emit(VisitDetailState(
          status: VisitDetailStatus.loaded, visit: visit, names: names));
    } catch (e) {
      emit(VisitDetailState(
          status: VisitDetailStatus.error, error: apiErrorMessage(e)));
    }
  }

  Future<String?> checkOut(Map<String, dynamic> body) async {
    try {
      await _repo.checkOut(id, body);
      await load();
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
