import 'package:bloc/bloc.dart';
import 'package:equatable/equatable.dart';

import '../../../core/network/api_error.dart';
import '../data/warehouse_repository.dart';

enum WarehouseDetailStatus { loading, loaded, error }

class WarehouseDetailState extends Equatable {
  const WarehouseDetailState({
    this.status = WarehouseDetailStatus.loading,
    this.warehouse = const {},
    this.stocks = const [],
    this.movements = const [],
    this.names = const {},
    this.error,
  });

  final WarehouseDetailStatus status;
  final Map<String, dynamic> warehouse;
  final List<Map<String, dynamic>> stocks;
  final List<Map<String, dynamic>> movements; // son hareketler
  final Map<String, String> names; // productId -> ad
  final String? error;

  @override
  List<Object?> get props =>
      [status, warehouse, stocks, movements, names, error];
}

class WarehouseDetailCubit extends Cubit<WarehouseDetailState> {
  WarehouseDetailCubit(this._repo, this.id)
      : super(const WarehouseDetailState()) {
    load();
  }

  final WarehouseRepository _repo;
  final String id;

  Future<void> load() async {
    emit(const WarehouseDetailState(status: WarehouseDetailStatus.loading));
    try {
      final warehouse = await _repo.detail(id);
      final stocks = await _repo.stocks(id);
      final names = await _repo.productNames();
      // Hareketler ek bilgi: alinamazsa detay yine acilir.
      var movements = const <Map<String, dynamic>>[];
      try {
        movements = await _repo.movements(id);
      } catch (_) {}
      emit(WarehouseDetailState(
        status: WarehouseDetailStatus.loaded,
        warehouse: warehouse,
        stocks: stocks,
        movements: movements,
        names: {
          ...names,
          // Ad listesi 100 urunle sinirli; depodaki urunlerin adi stok satirinda gelir.
          for (final s in stocks)
            if ((s['product_name'] ?? '').toString().isNotEmpty)
              '${s['product_id']}': '${s['product_name']}',
        },
      ));
    } catch (e) {
      emit(WarehouseDetailState(
          status: WarehouseDetailStatus.error, error: apiErrorMessage(e)));
    }
  }

  Future<String?> setActive(bool active) async {
    try {
      await _repo.update(id, {'is_active': active});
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
