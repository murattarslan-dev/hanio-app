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
    this.contact,
    this.error,
  });

  final OrderDetailStatus status;
  final Map<String, dynamic> order;
  final String customerName;

  /// Siparise bagli yetkili kisi (orders.contact_id) — ad, unvan, telefon, e-posta.
  final Map<String, dynamic>? contact;
  final String? error;

  @override
  List<Object?> get props => [status, order, customerName, contact, error];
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
      Map<String, dynamic>? contact;
      final cid = (order['customer_id'] ?? '').toString();
      final ctId = (order['contact_id'] ?? '').toString();
      await Future.wait([
        () async {
          try {
            name = (await _repo.partnerNames())[cid] ?? '';
          } catch (_) {}
        }(),
        () async {
          if (ctId.isEmpty) return;
          try {
            for (final c in await _repo.contacts(cid)) {
              if ('${c['id']}' == ctId) contact = c;
            }
          } catch (_) {}
        }(),
      ]);
      emit(OrderDetailState(
          status: OrderDetailStatus.loaded,
          order: order,
          customerName: name,
          contact: contact));
    } catch (e) {
      emit(OrderDetailState(
          status: OrderDetailStatus.error, error: apiErrorMessage(e)));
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

  Future<String?> deliver(List<Map<String, dynamic>> lines,
      {DateTime? deliveredAt, String? contactId}) async {
    try {
      await deliverOrThrow(lines,
          deliveredAt: deliveredAt, contactId: contactId);
      return null;
    } catch (e) {
      return apiErrorMessage(e);
    }
  }

  /// Hata firlatan teslimat (SKT onayi akisi icin: expired_lot yakalanir).
  Future<void> deliverOrThrow(List<Map<String, dynamic>> lines,
      {DateTime? deliveredAt,
      String? contactId,
      bool allowExpired = false}) async {
    await _repo.deliver(id, lines,
        deliveredAt: deliveredAt,
        contactId: contactId,
        allowExpired: allowExpired);
    await load();
  }
}
