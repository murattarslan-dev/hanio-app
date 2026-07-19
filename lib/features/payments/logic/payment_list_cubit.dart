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
    this.error,
  });

  final PaymentListStatus status;
  final List<Map<String, dynamic>> items;
  final Map<String, String> names;
  final String? error;

  @override
  List<Object?> get props => [status, items, names, error];
}

class PaymentListCubit extends Cubit<PaymentListState> {
  PaymentListCubit(this._repo) : super(const PaymentListState()) {
    load();
  }

  final PaymentRepository _repo;

  Future<void> load() async {
    emit(const PaymentListState(status: PaymentListStatus.loading));
    try {
      final items = await _repo.list();
      Map<String, String> names = const {};
      try {
        names = await _repo.partnerNames();
      } catch (_) {}
      emit(PaymentListState(status: PaymentListStatus.loaded, items: items, names: names));
    } catch (e) {
      emit(PaymentListState(status: PaymentListStatus.error, error: apiErrorMessage(e)));
    }
  }
}
