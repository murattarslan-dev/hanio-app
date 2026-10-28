import 'package:bloc/bloc.dart';
import 'package:equatable/equatable.dart';

import '../../../core/network/api_error.dart';
import '../data/payment_repository.dart';

enum PaymentDetailStatus { loading, loaded, error }

class PaymentDetailState extends Equatable {
  const PaymentDetailState({
    this.status = PaymentDetailStatus.loading,
    this.payment = const {},
    this.customerName = '',
    this.error,
  });

  final PaymentDetailStatus status;
  final Map<String, dynamic> payment;
  final String customerName;
  final String? error;

  @override
  List<Object?> get props => [status, payment, customerName, error];
}

class PaymentDetailCubit extends Cubit<PaymentDetailState> {
  PaymentDetailCubit(this._repo, this.id) : super(const PaymentDetailState()) {
    load();
  }

  final PaymentRepository _repo;
  final String id;

  Future<void> load() async {
    emit(const PaymentDetailState(status: PaymentDetailStatus.loading));
    try {
      final payment = await _repo.detail(id);
      String name = '';
      final cid = (payment['customer_id'] ?? '').toString();
      if (cid.isNotEmpty) {
        try {
          final names = await _repo.partnerNames();
          name = names[cid] ?? '';
        } catch (_) {}
      }
      emit(PaymentDetailState(
          status: PaymentDetailStatus.loaded,
          payment: payment,
          customerName: name));
    } catch (e) {
      emit(PaymentDetailState(
          status: PaymentDetailStatus.error, error: apiErrorMessage(e)));
    }
  }
}
