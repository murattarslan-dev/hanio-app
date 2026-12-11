import 'package:bloc/bloc.dart';
import 'package:equatable/equatable.dart';

import '../../../core/network/api_error.dart';
import '../data/activity_repository.dart';
import 'activity_filter.dart';

enum ActivityListStatus { loading, loaded, error }

class ActivityListState extends Equatable {
  const ActivityListState({
    this.status = ActivityListStatus.loading,
    this.items = const [],
    this.filter = const ActivityFilter(),
    this.page = 1,
    this.pageSize = 20,
    this.total = 0,
    this.error,
  });

  final ActivityListStatus status;
  final List<Map<String, dynamic>> items;
  final ActivityFilter filter;
  final int page;
  final int pageSize;
  final int total;
  final String? error;

  ActivityListState copyWith({
    ActivityListStatus? status,
    List<Map<String, dynamic>>? items,
    ActivityFilter? filter,
    int? page,
    int? total,
    String? error,
  }) =>
      ActivityListState(
        status: status ?? this.status,
        items: items ?? this.items,
        filter: filter ?? this.filter,
        page: page ?? this.page,
        pageSize: pageSize,
        total: total ?? this.total,
        error: error,
      );

  @override
  List<Object?> get props => [status, items, filter, page, total, error];
}

class ActivityListCubit extends Cubit<ActivityListState> {
  ActivityListCubit(this._repo,
      {ActivityFilter initial = const ActivityFilter()})
      : super(ActivityListState(filter: initial));

  final ActivityRepository _repo;
  ActivityRepository get repository => _repo;

  /// [silent]: eylem sonrasi yenileme; liste spinner'a donmez.
  Future<void> load({int? page, bool silent = false}) async {
    final p = page ?? state.page;
    if (!silent) {
      emit(state.copyWith(status: ActivityListStatus.loading, page: p));
    }
    try {
      final res =
          await _repo.list(state.filter, page: p, limit: state.pageSize);
      emit(state.copyWith(
          status: ActivityListStatus.loaded,
          items: res.items,
          total: res.total,
          page: p));
    } catch (e) {
      emit(state.copyWith(
          status: ActivityListStatus.error, error: apiErrorMessage(e)));
    }
  }

  void setFilter(ActivityFilter f) {
    emit(state.copyWith(filter: f));
    load(page: 1);
  }

  void setQuery(String q) {
    if (q.trim() == state.filter.query) return;
    setFilter(state.filter.copyWith(query: q.trim()));
  }

  void setState(String s) {
    if (s == state.filter.state) return;
    setFilter(state.filter.copyWith(state: s));
  }

  /// Arama + tum filtreler ("Sonuç yok" eylemi).
  void clearAll() => setFilter(const ActivityFilter());
}
