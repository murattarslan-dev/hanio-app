import 'package:bloc/bloc.dart';
import 'package:equatable/equatable.dart';

import '../../../core/network/api_error.dart';
import '../data/dashboard_repository.dart';

enum DashboardStatus { loading, loaded, error }

class DashboardState extends Equatable {
  const DashboardState({
    this.status = DashboardStatus.loading,
    this.data = const {},
    this.period = 'month', // today | month | year
    this.error,
  });

  final DashboardStatus status;
  final Map<String, dynamic> data;
  final String period;
  final String? error;

  DashboardState copyWith({
    DashboardStatus? status,
    Map<String, dynamic>? data,
    String? period,
    String? error,
  }) =>
      DashboardState(
        status: status ?? this.status,
        data: data ?? this.data,
        period: period ?? this.period,
        error: error,
      );

  @override
  List<Object?> get props => [status, data, period, error];
}

class DashboardCubit extends Cubit<DashboardState> {
  DashboardCubit(this._repo) : super(const DashboardState()) {
    load();
  }

  final DashboardRepository _repo;

  Future<void> load() async {
    emit(state.copyWith(status: DashboardStatus.loading));
    try {
      final data = await _repo.summary(period: state.period);
      emit(state.copyWith(status: DashboardStatus.loaded, data: data));
    } catch (e) {
      emit(state.copyWith(status: DashboardStatus.error, error: apiErrorMessage(e)));
    }
  }

  void setPeriod(String period) {
    if (period == state.period) return;
    emit(state.copyWith(period: period));
    load();
  }
}
