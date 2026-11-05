import 'package:bloc/bloc.dart';
import 'package:equatable/equatable.dart';

import '../../../core/network/api_error.dart';
import '../data/visit_repository.dart';
import 'visit_rules.dart';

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

  /// [silent]: veri varken spinner'a donmez; sessiz yenileme hatasi mevcut
  /// veriyi silmez.
  Future<void> load({bool silent = false}) async {
    final keep = silent && state.status == VisitDetailStatus.loaded;
    if (!keep) emit(const VisitDetailState(status: VisitDetailStatus.loading));
    try {
      final visit = await _repo.detail(id);
      final names = await _repo.partnerNames(
          [(visit['customer_id'] ?? '').toString()],
          known: visitNamesFromRows([visit], state.names));
      if (isClosed) return;
      emit(VisitDetailState(
          status: VisitDetailStatus.loaded, visit: visit, names: names));
    } catch (e) {
      if (isClosed || keep) return;
      emit(VisitDetailState(
          status: VisitDetailStatus.error, error: apiErrorMessage(e)));
    }
  }

  Future<String?> checkOut(Map<String, dynamic> body) async {
    try {
      await _repo.checkOut(id, body);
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
