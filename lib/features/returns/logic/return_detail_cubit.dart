import 'package:bloc/bloc.dart';

import '../../../core/network/api_error.dart';
import '../data/return_repository.dart';

class ReturnDetailState {
  const ReturnDetailState(
      {this.loading = true,
      this.item,
      this.customerName = '',
      this.warehouseName = '',
      this.error,
      this.busy = false});

  /// Iptal istegi suruyor.
  final bool busy;
  final bool loading;
  final Map<String, dynamic>? item;
  final String customerName;
  final String warehouseName;
  final String? error;
}

class ReturnDetailCubit extends Cubit<ReturnDetailState> {
  ReturnDetailCubit(this._repo, this.id) : super(const ReturnDetailState());

  final ReturnRepository _repo;
  final String id;

  /// Asagi cekip yenileme: veri varken spinner gosterilmez; hata olursa
  /// mevcut kayit ekranda kalir.
  /// Hata mesajini (ya da null) dondurur.
  Future<String?> refresh() async {
    _refreshError = null;
    await load(silent: state.item != null);
    return _refreshError;
  }

  String? _refreshError;

  Future<void> load({bool silent = false}) async {
    if (!silent) emit(const ReturnDetailState());
    try {
      final r = await _repo.detail(id);
      final names = '${r['customer_name'] ?? ''}'.isNotEmpty
          ? {'${r['customer_id']}': '${r['customer_name']}'}
          : await _repo.partnerNames();
      Map<String, String> wh = const {};
      try {
        wh = await _repo.warehouseNames();
      } catch (_) {
        // Depo adi yalniz etiket: alinamazsa "Depo" satiri gizlenir, kayit
        // ve tutarlar etkilenmez.
      }
      emit(ReturnDetailState(
        loading: false,
        item: r,
        customerName: names['${r['customer_id']}'] ?? '',
        warehouseName: wh['${r['warehouse_id']}'] ?? '',
      ));
    } catch (e) {
      if (silent) {
        _refreshError = apiErrorMessage(e);
        return;
      }
      emit(ReturnDetailState(loading: false, error: apiErrorMessage(e)));
    }
  }

  /// Iptal eder; hata mesajini (ya da basarida null) dondurur.
  Future<String?> cancel(String reason) async {
    final s = state;
    emit(ReturnDetailState(
        loading: false,
        item: s.item,
        customerName: s.customerName,
        warehouseName: s.warehouseName,
        busy: true));
    try {
      final r = await _repo.cancel(id, reason: reason);
      emit(ReturnDetailState(
          loading: false,
          item: {...?s.item, ...r},
          customerName: s.customerName,
          warehouseName: s.warehouseName));
      return null;
    } catch (e) {
      emit(ReturnDetailState(
          loading: false,
          item: s.item,
          customerName: s.customerName,
          warehouseName: s.warehouseName));
      return apiErrorMessage(e);
    }
  }
}
