import 'package:bloc/bloc.dart';
import 'package:equatable/equatable.dart';

import '../../../core/network/api_error.dart';
import '../data/order_repository.dart';

enum OrderDetailStatus { loading, loaded, error }

class OrderDetailState extends Equatable {
  const OrderDetailState({
    this.status = OrderDetailStatus.loading,
    this.order = const {},
    this.customerName = '',
    this.error,
  });

  final OrderDetailStatus status;
  final Map<String, dynamic> order;
  final String customerName;
  final String? error;

  @override
  List<Object?> get props => [status, order, customerName, error];
}

class OrderDetailCubit extends Cubit<OrderDetailState> {
  OrderDetailCubit(this._repo, this.id) : super(const OrderDetailState()) {
    load();
  }

  final OrderRepository _repo;
  final String id;

  Future<void> load() async {
    emit(const OrderDetailState(status: OrderDetailStatus.loading));
    try {
      final order = await _repo.detail(id);
      String name = '';
      try {
        final names = await _repo.partnerNames();
        name = names[(order['customer_id'] ?? '').toString()] ?? '';
      } catch (_) {}
      emit(OrderDetailState(status: OrderDetailStatus.loaded, order: order, customerName: name));
    } catch (e) {
      emit(OrderDetailState(status: OrderDetailStatus.error, error: apiErrorMessage(e)));
    }
  }

  Future<String?> setStatus(String status) async {
    try {
      await _repo.setStatus(id, status);
      await load();
      return null;
    } catch (e) {
      return apiErrorMessage(e);
    }
  }

  Future<String?> deliver(List<Map<String, dynamic>> lines, {DateTime? deliveredAt, String? contactId}) async {
    try {
      await _repo.deliver(id, lines, deliveredAt: deliveredAt, contactId: contactId);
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
