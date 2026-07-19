import 'package:bloc/bloc.dart';
import 'package:equatable/equatable.dart';

import '../../../core/network/api_error.dart';
import '../data/order_repository.dart';

enum OrderListStatus { loading, loaded, error }

class OrderListState extends Equatable {
  const OrderListState({
    this.status = OrderListStatus.loading,
    this.items = const [],
    this.names = const {},
    this.filterStatus = '',
    this.filterPayment = '',
    this.error,
  });

  final OrderListStatus status;
  final List<Map<String, dynamic>> items;
  final Map<String, String> names;
  final String filterStatus;
  final String filterPayment;
  final String? error;

  OrderListState copyWith({
    OrderListStatus? status,
    List<Map<String, dynamic>>? items,
    Map<String, String>? names,
    String? filterStatus,
    String? filterPayment,
    String? error,
  }) =>
      OrderListState(
        status: status ?? this.status,
        items: items ?? this.items,
        names: names ?? this.names,
        filterStatus: filterStatus ?? this.filterStatus,
        filterPayment: filterPayment ?? this.filterPayment,
        error: error,
      );

  @override
  List<Object?> get props => [status, items, names, filterStatus, filterPayment, error];
}

class OrderListCubit extends Cubit<OrderListState> {
  OrderListCubit(this._repo) : super(const OrderListState()) {
    load();
  }

  final OrderRepository _repo;

  Future<void> load() async {
    emit(state.copyWith(status: OrderListStatus.loading));
    try {
      final items = await _repo.list(
        status: state.filterStatus,
        paymentStatus: state.filterPayment,
      );
      var names = state.names;
      if (names.isEmpty) {
        try {
          names = await _repo.partnerNames();
        } catch (_) {}
      }
      emit(state.copyWith(status: OrderListStatus.loaded, items: items, names: names));
    } catch (e) {
      emit(state.copyWith(status: OrderListStatus.error, error: apiErrorMessage(e)));
    }
  }

  void setStatus(String s) {
    emit(state.copyWith(filterStatus: s));
    load();
  }

  void setPayment(String p) {
    emit(state.copyWith(filterPayment: p));
    load();
  }
}
