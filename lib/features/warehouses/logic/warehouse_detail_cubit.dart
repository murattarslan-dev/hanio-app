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
    this.expiring = 0,
    this.expired = 0,
    this.error,
    this.movementsError,
    this.expiringError,
  });

  final WarehouseDetailStatus status;
  final Map<String, dynamic> warehouse;
  final List<Map<String, dynamic>> stocks;
  final List<Map<String, dynamic>> movements; // son hareketler
  final Map<String, String> names; // productId -> ad
  /// SKT'si 30 gun icinde dolacak / gecmis parti-seri satiri sayisi.
  final int expiring;
  final int expired;
  final String? error;

  /// Ek bilgiler alinamazsa detay yine acilir; ilgili kart hatayi gosterir
  /// ("hareket yok" / "0" gibi gorunmez).
  final String? movementsError;
  final String? expiringError;

  bool get active => warehouse['is_active'] != false;

  /// Stok degeri (TRY): miktar x agirlikli ortalama maliyet.
  double get stockValue => stocks.fold<double>(
      0, (s, e) => s + ((e['stock_value'] as num?)?.toDouble() ?? 0));

  @override
  List<Object?> get props => [
        status,
        warehouse,
        stocks,
        movements,
        names,
        expiring,
        expired,
        error,
        movementsError,
        expiringError,
      ];
}

class WarehouseDetailCubit extends Cubit<WarehouseDetailState> {
  WarehouseDetailCubit(this._repo, this.id)
      : super(const WarehouseDetailState()) {
    load();
  }

  final WarehouseRepository _repo;
  final String id;

  /// [silent]: veri varken (aksiyon sonrasi / sayfaya donunce) spinner'a
  /// cevirmeden yeniler; hata olursa mevcut veri korunur.
  Future<void> load({bool silent = false}) async {
    final keep = silent && state.status == WarehouseDetailStatus.loaded;
    if (!keep) {
      emit(const WarehouseDetailState(status: WarehouseDetailStatus.loading));
    }
    try {
      final warehouse = await _repo.detail(id);
      final stocks = await _repo.stocks(id);
      final names = await _repo.productNames();
      // Hareketler ve SKT sayisi ek bilgi: alinamazsa detay yine acilir,
      // hata ilgili kartta "Tekrar dene" ile gorunur.
      var movements = const <Map<String, dynamic>>[];
      String? movementsError;
      try {
        movements = await _repo.movements(id);
      } catch (e) {
        movementsError = apiErrorMessage(e);
      }
      var exp = (total: 0, expired: 0);
      String? expiringError;
      try {
        exp = await _repo.expiringCount(id);
      } catch (e) {
        expiringError = apiErrorMessage(e);
      }
      emit(WarehouseDetailState(
        status: WarehouseDetailStatus.loaded,
        warehouse: warehouse,
        stocks: stocks,
        movements: movements,
        expiring: exp.total,
        expired: exp.expired,
        movementsError: movementsError,
        expiringError: expiringError,
        names: {
          ...names,
          // Ad listesi 100 urunle sinirli; depodaki urunlerin adi stok satirinda gelir.
          for (final s in stocks)
            if ((s['product_name'] ?? '').toString().isNotEmpty)
              '${s['product_id']}': '${s['product_name']}',
        },
      ));
    } catch (e) {
      if (keep) return;
      emit(WarehouseDetailState(
          status: WarehouseDetailStatus.error, error: apiErrorMessage(e)));
    }
  }

  /// Depoyu pasife alir ya da yeniden aktif eder; hata mesaji ya da null.
  Future<String?> setActive(bool active) async {
    try {
      if (active) {
        await _repo.activate(id);
      } else {
        await _repo.deactivate(id);
      }
      await load(silent: true);
      return null;
    } catch (e) {
      return apiErrorMessage(e);
    }
  }
}
