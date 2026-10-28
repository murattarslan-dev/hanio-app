import 'package:bloc/bloc.dart';
import 'package:equatable/equatable.dart';

import '../../../core/network/api_error.dart';
import '../data/order_repository.dart';

enum OrderListStatus { loading, loaded, error }

const _keep = Object();

class OrderFilter extends Equatable {
  const OrderFilter({
    this.status = '',
    this.paymentStatus = '',
    this.deliveryStatus = '',
    this.customerId,
    this.dateFrom,
    this.dateTo,
    this.minTotal,
    this.maxTotal,
  });

  final String status;
  final String paymentStatus;
  final String deliveryStatus;
  final String? customerId;
  final String? dateFrom;
  final String? dateTo;
  final double? minTotal;
  final double? maxTotal;

  /// Hızlı çipler (durum/ödeme) dışındaki gelişmiş filtre sayısı.
  int get advancedCount =>
      (deliveryStatus.isNotEmpty ? 1 : 0) +
      (customerId != null ? 1 : 0) +
      (dateFrom != null ? 1 : 0) +
      (dateTo != null ? 1 : 0) +
      (minTotal != null ? 1 : 0) +
      (maxTotal != null ? 1 : 0);

  OrderFilter copyWith({
    String? status,
    String? paymentStatus,
    String? deliveryStatus,
    Object? customerId = _keep,
    Object? dateFrom = _keep,
    Object? dateTo = _keep,
    Object? minTotal = _keep,
    Object? maxTotal = _keep,
  }) =>
      OrderFilter(
        status: status ?? this.status,
        paymentStatus: paymentStatus ?? this.paymentStatus,
        deliveryStatus: deliveryStatus ?? this.deliveryStatus,
        customerId:
            customerId == _keep ? this.customerId : customerId as String?,
        dateFrom: dateFrom == _keep ? this.dateFrom : dateFrom as String?,
        dateTo: dateTo == _keep ? this.dateTo : dateTo as String?,
        minTotal: minTotal == _keep ? this.minTotal : minTotal as double?,
        maxTotal: maxTotal == _keep ? this.maxTotal : maxTotal as double?,
      );

  @override
  List<Object?> get props => [
        status,
        paymentStatus,
        deliveryStatus,
        customerId,
        dateFrom,
        dateTo,
        minTotal,
        maxTotal
      ];
}

class OrderListState extends Equatable {
  const OrderListState({
    this.status = OrderListStatus.loading,
    this.items = const [],
    this.names = const {},
    this.filter = const OrderFilter(),
    this.page = 1,
    this.pageSize = 20,
    this.total = 0,
    this.error,
  });

  final OrderListStatus status;
  final List<Map<String, dynamic>> items;
  final Map<String, String> names;
  final OrderFilter filter;
  final int page;
  final int pageSize;
  final int total;
  final String? error;

  int get totalPages => total <= 0 ? 1 : ((total + pageSize - 1) ~/ pageSize);

  // orders_list_page geriye donuk erisim
  String get filterStatus => filter.status;
  String get filterPayment => filter.paymentStatus;

  OrderListState copyWith({
    OrderListStatus? status,
    List<Map<String, dynamic>>? items,
    Map<String, String>? names,
    OrderFilter? filter,
    int? page,
    int? total,
    String? error,
  }) =>
      OrderListState(
        status: status ?? this.status,
        items: items ?? this.items,
        names: names ?? this.names,
        filter: filter ?? this.filter,
        page: page ?? this.page,
        pageSize: pageSize,
        total: total ?? this.total,
        error: error,
      );

  @override
  List<Object?> get props =>
      [status, items, names, filter, page, pageSize, total, error];
}

class OrderListCubit extends Cubit<OrderListState> {
  OrderListCubit(this._repo) : super(const OrderListState()) {
    load();
  }

  final OrderRepository _repo;

  Future<void> load() async {
    emit(state.copyWith(status: OrderListStatus.loading));
    try {
      final f = state.filter;
      final r = await _repo.list(
        status: f.status,
        paymentStatus: f.paymentStatus,
        deliveryStatus: f.deliveryStatus,
        customerId: f.customerId,
        dateFrom: f.dateFrom,
        dateTo: f.dateTo,
        minTotal: f.minTotal,
        maxTotal: f.maxTotal,
        page: state.page,
        limit: state.pageSize,
      );
      var names = state.names;
      if (names.isEmpty) {
        try {
          names = await _repo.partnerNames();
        } catch (_) {}
      }
      emit(state.copyWith(
          status: OrderListStatus.loaded,
          items: r.items,
          total: r.total,
          names: names));
    } catch (e) {
      emit(state.copyWith(
          status: OrderListStatus.error, error: apiErrorMessage(e)));
    }
  }

  void setStatus(String s) {
    emit(state.copyWith(filter: state.filter.copyWith(status: s), page: 1));
    load();
  }

  void setPayment(String p) {
    emit(state.copyWith(
        filter: state.filter.copyWith(paymentStatus: p), page: 1));
    load();
  }

  void applyFilter(OrderFilter f) {
    emit(state.copyWith(filter: f, page: 1));
    load();
  }

  void setPage(int p) {
    if (p < 1 || p > state.totalPages || p == state.page) return;
    emit(state.copyWith(page: p));
    load();
  }
}
