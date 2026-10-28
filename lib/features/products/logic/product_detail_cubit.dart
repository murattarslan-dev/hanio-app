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
    this.error,
  });

  final ProductDetailStatus status;
  final Map<String, dynamic> product;
  final List<Map<String, dynamic>> stocks; // depo bazinda stok
  final String? error;

  @override
  List<Object?> get props => [status, product, stocks, error];
}

class ProductDetailCubit extends Cubit<ProductDetailState> {
  ProductDetailCubit(this._repo, this.id) : super(const ProductDetailState()) {
    load();
  }

  final ProductRepository _repo;
  final String id;

  Future<void> load() async {
    emit(const ProductDetailState(status: ProductDetailStatus.loading));
    try {
      final product = await _repo.detail(id);
      // Depo stoklari ek bilgi: alinamazsa urun yine acilir.
      var stocks = const <Map<String, dynamic>>[];
      try {
        stocks = await _repo.stocks(id);
      } catch (_) {}
      emit(ProductDetailState(
          status: ProductDetailStatus.loaded,
          product: product,
          stocks: stocks));
    } catch (e) {
      emit(ProductDetailState(
          status: ProductDetailStatus.error, error: apiErrorMessage(e)));
    }
  }

  Future<String?> setImage(XFile file) async {
    try {
      await _repo.setImage(id, file);
      await load();
      return null;
    } catch (e) {
      return apiErrorMessage(e);
    }
  }

  /// Urun silinmez; pasife alinir (is_active=false) ya da yeniden aktiflesir.
  Future<String?> setActive(bool active) async {
    try {
      await _repo.update(id, {'is_active': active});
      await load();
      return null;
    } catch (e) {
      return apiErrorMessage(e);
    }
  }
}
