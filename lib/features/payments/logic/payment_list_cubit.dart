import 'package:bloc/bloc.dart';
import 'package:equatable/equatable.dart';

import '../../../core/network/api_error.dart';
import '../data/payment_repository.dart';

enum PaymentListStatus { loading, loaded, error }

class PaymentListState extends Equatable {
  const PaymentListState({
    this.status = PaymentListStatus.loading,
    this.items = const [],
    this.names = const {},
    this.page = 1,
    this.pageSize = 20,
    this.total = 0,
    this.error,
  });

  final PaymentListStatus status;
  final List<Map<String, dynamic>> items;
  final Map<String, String> names;
  final int page;
  final int pageSize;
  final int total;
  final String? error;

  int get totalPages => total <= 0 ? 1 : ((total + pageSize - 1) ~/ pageSize);

  PaymentListState copyWith({
    PaymentListStatus? status,
    List<Map<String, dynamic>>? items,
    Map<String, String>? names,
    int? page,
    int? total,
    String? error,
  }) =>
      PaymentListState(
        status: status ?? this.status,
        items: items ?? this.items,
        names: names ?? this.names,
        page: page ?? this.page,
        pageSize: pageSize,
        total: total ?? this.total,
        error: error,
      );

  @override
  List<Object?> get props =>
      [status, items, names, page, pageSize, total, error];
}

class PaymentListCubit extends Cubit<PaymentListState> {
  PaymentListCubit(this._repo) : super(const PaymentListState()) {
    load();
  }

  final PaymentRepository _repo;

  Future<void> load() async {
    emit(state.copyWith(status: PaymentListStatus.loading));
    try {
      final r = await _repo.list(page: state.page, limit: state.pageSize);
      Map<String, String> names = state.names;
      if (names.isEmpty) {
        try {
          names = await _repo.partnerNames();
        } catch (_) {}
      }
      emit(state.copyWith(
          status: PaymentListStatus.loaded,
          items: r.items,
          total: r.total,
          names: names));
    } catch (e) {
      emit(state.copyWith(
          status: PaymentListStatus.error, error: apiErrorMessage(e)));
    }
  }

  void setPage(int p) {
    if (p < 1 || p > state.totalPages || p == state.page) return;
    emit(state.copyWith(page: p));
    load();
  }
}
