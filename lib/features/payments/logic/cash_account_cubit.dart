import 'package:bloc/bloc.dart';
import 'package:equatable/equatable.dart';

import '../../../core/network/api_error.dart';
import '../data/payment_repository.dart';

/// Hesap tipleri (API) ve etiketleri.
const accountTypeLabels = {
  'cash': 'Nakit kasa',
  'bank': 'Banka',
  'credit_card': 'Kredi Kartı',
  'check_portfolio': 'Çek/Senet portföyü',
};

/// Hareket filtreleri: '' = tumu.
const accountTxFilters = {
  '': 'Tümü',
  'payment': 'Tahsilat/Ödeme',
  'transfer': 'Aktarım',
  'commission': 'Komisyon',
};

enum CashAccountStatus { loading, loaded, error }

class CashAccountState extends Equatable {
  const CashAccountState({
    this.status = CashAccountStatus.loading,
    this.account = const {},
    this.summary = const {},
    this.items = const [],
    this.total = 0,
    this.page = 1,
    this.filter = '',
    this.txLoading = false,
    this.error,
  });

  static const pageSize = 20;

  final CashAccountStatus status;
  final Map<String, dynamic> account;

  /// {total_in, total_out, commission_total, commission_count, transferred_out}
  final Map<String, dynamic> summary;
  final List<Map<String, dynamic>> items;
  final int total;
  final int page;
  final String filter;

  /// Yalniz hareket listesi yenilenirken (filtre/sayfa); ust kisim yerinde kalir.
  final bool txLoading;
  final String? error;

  double _num(Object? v) => v is num ? v.toDouble() : double.tryParse('${v ?? ''}') ?? 0;

  double get balance => _num(account['balance']);
  double get commissionRate => _num(account['commission_rate']);
  double get commissionTotal => _num(summary['commission_total']);
  int get commissionCount => _num(summary['commission_count']).toInt();
  double get transferredOut => _num(summary['transferred_out']);
  double get totalIn => _num(summary['total_in']);
  String get currency => (account['currency'] ?? 'TRY').toString();

  /// Bakiye varsa baska hesaba aktarilabilir (portfoy haric: o senetle cikar).
  bool get canTransfer => balance > 0 && account['type'] != 'check_portfolio';

  CashAccountState copyWith({
    CashAccountStatus? status,
    Map<String, dynamic>? account,
    Map<String, dynamic>? summary,
    List<Map<String, dynamic>>? items,
    int? total,
    int? page,
    String? filter,
    bool? txLoading,
    String? error,
  }) =>
      CashAccountState(
        status: status ?? this.status,
        account: account ?? this.account,
        summary: summary ?? this.summary,
        items: items ?? this.items,
        total: total ?? this.total,
        page: page ?? this.page,
        filter: filter ?? this.filter,
        txLoading: txLoading ?? this.txLoading,
        error: error,
      );

  @override
  List<Object?> get props => [status, account, summary, items, total, page, filter, txLoading, error];
}

/// Hesap detayi: bakiye + komisyon ozeti ve filtrelenebilir hareket listesi.
class CashAccountCubit extends Cubit<CashAccountState> {
  CashAccountCubit(this._repo, this.id) : super(const CashAccountState()) {
    load();
  }

  final PaymentRepository _repo;
  final String id;

  Future<void> load() async {
    if (state.status != CashAccountStatus.loaded) {
      emit(state.copyWith(status: CashAccountStatus.loading));
    }
    try {
      final head = await _repo.cashAccount(id);
      final tx =
          await _repo.accountTransactions(id, type: state.filter, page: state.page, limit: CashAccountState.pageSize);
      if (isClosed) return;
      emit(state.copyWith(
        status: CashAccountStatus.loaded,
        account: Map<String, dynamic>.from((head['account'] as Map?) ?? const {}),
        summary: Map<String, dynamic>.from((head['summary'] as Map?) ?? const {}),
        items: tx.items,
        total: tx.total,
      ));
    } catch (e) {
      if (isClosed) return;
      emit(state.copyWith(status: CashAccountStatus.error, error: apiErrorMessage(e)));
    }
  }

  Future<void> _loadTx({required String filter, required int page}) async {
    emit(state.copyWith(filter: filter, page: page, txLoading: true));
    try {
      final tx = await _repo.accountTransactions(id, type: filter, page: page, limit: CashAccountState.pageSize);
      if (isClosed) return;
      emit(state.copyWith(items: tx.items, total: tx.total, txLoading: false));
    } catch (e) {
      if (isClosed) return;
      emit(state.copyWith(txLoading: false, error: apiErrorMessage(e)));
    }
  }

  Future<void> setFilter(String f) => _loadTx(filter: f, page: 1);

  Future<void> setPage(int p) => _loadTx(filter: state.filter, page: p);

  /// Aktarimi geri alir; basariliysa ozet ve liste yenilenir. Hata mesaji ya da null.
  Future<String?> undoTransfer(String transferId) async {
    try {
      await _repo.deleteTransfer(transferId);
      await load();
      return null;
    } catch (e) {
      return apiErrorMessage(e);
    }
  }

  /// Ad / varsayilan komisyon orani / likitlik guncelle. Hata mesaji ya da null.
  Future<String?> update(Map<String, dynamic> body) async {
    try {
      final acc = await _repo.updateCashAccount(id, body);
      if (!isClosed) emit(state.copyWith(account: acc));
      return null;
    } catch (e) {
      return apiErrorMessage(e);
    }
  }
}
