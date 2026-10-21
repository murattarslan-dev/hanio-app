import 'package:bloc/bloc.dart';

import '../../../core/network/api_error.dart';
import '../data/return_repository.dart';

class ReturnDetailState {
  const ReturnDetailState(
      {this.loading = true, this.item, this.customerName = '', this.warehouseName = '', this.error});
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

  Future<void> load() async {
    emit(const ReturnDetailState());
    try {
      final r = await _repo.detail(id);
      final names = await _repo.partnerNames();
      Map<String, String> wh = const {};
      try {
        wh = await _repo.warehouseNames();
      } catch (_) {}
      emit(ReturnDetailState(
        loading: false,
        item: r,
        customerName: names['${r['customer_id']}'] ?? '',
        warehouseName: wh['${r['warehouse_id']}'] ?? '',
      ));
    } catch (e) {
      emit(ReturnDetailState(loading: false, error: apiErrorMessage(e)));
    }
  }
}
