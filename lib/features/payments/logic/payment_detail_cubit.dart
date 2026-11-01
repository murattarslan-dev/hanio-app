import 'package:bloc/bloc.dart';
import 'package:equatable/equatable.dart';

import '../../../core/network/api_error.dart';
import '../data/payment_repository.dart';

enum PaymentDetailStatus { loading, loaded, error }

class PaymentDetailState extends Equatable {
  const PaymentDetailState({
    this.status = PaymentDetailStatus.loading,
    this.payment = const {},
    this.busy = false,
    this.error,
  });

  final PaymentDetailStatus status;

  /// GET /payments/:id: customer_name, account_name, user_name, allocations,
  /// checks, unallocated_amount, can_cancel, cancel_block, can_allocate.
  final Map<String, dynamic> payment;

  /// Iptal / dagitim islemi suruyor (dugmeler kilitli).
  final bool busy;
  final String? error;

  PaymentDetailState copyWith(
          {PaymentDetailStatus? status,
          Map<String, dynamic>? payment,
          bool? busy}) =>
      PaymentDetailState(
        status: status ?? this.status,
        payment: payment ?? this.payment,
        busy: busy ?? this.busy,
        error: error,
      );

  @override
  List<Object?> get props => [status, payment, busy, error];
}

class PaymentDetailCubit extends Cubit<PaymentDetailState> {
  PaymentDetailCubit(this._repo, this.id) : super(const PaymentDetailState()) {
    load();
  }

  final PaymentRepository _repo;
  final String id;

  PaymentRepository get repository => _repo;

  Future<void> load() async {
    if (state.status != PaymentDetailStatus.loaded) {
      emit(const PaymentDetailState(status: PaymentDetailStatus.loading));
    }
    try {
      final payment = await _repo.detail(id);
      if (isClosed) return;
      emit(PaymentDetailState(
          status: PaymentDetailStatus.loaded, payment: payment));
    } catch (e) {
      if (isClosed) return;
      emit(PaymentDetailState(
          status: PaymentDetailStatus.error, error: apiErrorMessage(e)));
    }
  }

  /// Islem yanit olarak guncel kaydi doner; basarida null, hatada mesaj.
  Future<String?> _run(Future<Map<String, dynamic>> Function() op) async {
    if (state.busy) return null;
    emit(state.copyWith(busy: true));
    try {
      final p = await op();
      if (isClosed) return null;
      emit(state.copyWith(
          busy: false,
          payment: p.containsKey('id') ? p : {...state.payment, ...p}));
      return null;
    } catch (e) {
      if (!isClosed) emit(state.copyWith(busy: false));
      return apiErrorMessage(e);
    }
  }

  /// Ters kayitla iptal.
  /// Taslak (otomatik KDV) odemeyi onaylar.
  Future<String?> confirm(Map<String, dynamic> body) =>
      _run(() => _repo.confirm(id, body));

  Future<String?> cancel(String reason) =>
      _run(() => _repo.cancel(id, reason: reason.trim()));

  /// Acikta kalan tutari en eski vadeli taksitlere bagla.
  Future<String?> allocateAuto() => _run(() => _repo.allocate(id, auto: true));

  /// Fatura/belge ekle (yuklenmis dosya); basarida kayit yeniden okunur.
  Future<String?> addAttachment(Map<String, dynamic> file) async {
    try {
      await _repo.addPaymentAttachment(id, file);
      await load();
      return null;
    } catch (e) {
      return apiErrorMessage(e);
    }
  }

  Future<String?> removeAttachment(String attachmentId) async {
    try {
      await _repo.deletePaymentAttachment(id, attachmentId);
      await load();
      return null;
    } catch (e) {
      return apiErrorMessage(e);
    }
  }

  /// Dagitimi coz (tutar acikta kalir).
  Future<String?> release(String allocationId) =>
      _run(() => _repo.releaseAllocation(id, allocationId));
}
