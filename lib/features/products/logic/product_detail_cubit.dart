import 'package:bloc/bloc.dart';
import 'package:equatable/equatable.dart';
import 'package:image_picker/image_picker.dart';

import '../../../core/network/api_error.dart';
import '../data/product_repository.dart';

enum ProductDetailStatus { loading, loaded, error }

class ProductDetailState extends Equatable {
  const ProductDetailState({
    this.status = ProductDetailStatus.loading,
    this.product = const {},
    this.stocks = const [],
    this.stocksError,
    this.busy = false,
    this.error,
  });

  final ProductDetailStatus status;
  final Map<String, dynamic> product;
  final List<Map<String, dynamic>> stocks; // depo bazinda stok

  /// Depo stoklari alinamadiysa hata metni ("hicbir depoda yok" ile karismasin).
  final String? stocksError;

  /// Gorsel degistirme / pasife alma surerken: ekran yerinde kalir, yerel
  /// ilerleme gosterilir.
  final bool busy;
  final String? error;

  ProductDetailState copyWith({
    List<Map<String, dynamic>>? stocks,
    String? stocksError,
    bool clearStocksError = false,
    bool? busy,
  }) =>
      ProductDetailState(
        status: status,
        product: product,
        stocks: stocks ?? this.stocks,
        stocksError:
            clearStocksError ? null : (stocksError ?? this.stocksError),
        busy: busy ?? this.busy,
        error: error,
      );

  @override
  List<Object?> get props =>
      [status, product, stocks, stocksError, busy, error];
}

class ProductDetailCubit extends Cubit<ProductDetailState> {
  ProductDetailCubit(this._repo, this.id) : super(const ProductDetailState()) {
    load();
  }

  final ProductRepository _repo;
  final String id;

  /// [silent]: veri varken ekran spinner'a donmez (aksiyon sonrasi, geri
  /// donuste, asagi cekip yenilemede). Basarisiz sessiz yenileme eski veriyi
  /// korur.
  Future<void> load({bool silent = false}) async {
    final keep = silent && state.status == ProductDetailStatus.loaded;
    if (!keep) {
      emit(const ProductDetailState(status: ProductDetailStatus.loading));
    }
    try {
      final product = await _repo.detail(id);
      // Depo stoklari ek bilgi: alinamazsa urun yine acilir, kartta hata cikar.
      var stocks = const <Map<String, dynamic>>[];
      String? stocksError;
      try {
        stocks = await _repo.stocks(id);
      } catch (e) {
        stocksError = apiErrorMessage(e);
      }
      if (isClosed) return;
      emit(ProductDetailState(
          status: ProductDetailStatus.loaded,
          product: product,
          stocks: stocks,
          stocksError: stocksError,
          busy: state.busy));
    } catch (e) {
      if (isClosed || keep) return;
      emit(ProductDetailState(
          status: ProductDetailStatus.error, error: apiErrorMessage(e)));
    }
  }

  /// Yalniz depo stoklarini yeniden dener (kart icindeki "Tekrar dene").
  Future<void> reloadStocks() async {
    emit(state.copyWith(clearStocksError: true, busy: state.busy));
    try {
      final stocks = await _repo.stocks(id);
      if (!isClosed) emit(state.copyWith(stocks: stocks));
    } catch (e) {
      if (!isClosed) emit(state.copyWith(stocksError: apiErrorMessage(e)));
    }
  }

  Future<String?> _busy(Future<void> Function() action) async {
    emit(state.copyWith(busy: true));
    try {
      await action();
      await load(silent: true);
      return null;
    } catch (e) {
      return apiErrorMessage(e);
    } finally {
      if (!isClosed) emit(state.copyWith(busy: false));
    }
  }

  Future<String?> setImage(XFile file) => _busy(() => _repo.setImage(id, file));

  /// Urun silinmez; pasife alinir (is_active=false) ya da yeniden aktiflesir.
  Future<String?> setActive(bool active) =>
      _busy(() => _repo.update(id, {'is_active': active}));
}
