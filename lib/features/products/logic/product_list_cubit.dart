import 'package:bloc/bloc.dart';
import 'package:equatable/equatable.dart';

import '../../../core/network/api_error.dart';
import '../data/product_repository.dart';

enum ProductListStatus { loading, loaded, error }

class ProductFilter extends Equatable {
  const ProductFilter({this.q = '', this.category, this.brand, this.priceMin, this.priceMax});
  final String q;
  final String? category;
  final String? brand;
  final double? priceMin;
  final double? priceMax;

  int get activeCount =>
      (category != null ? 1 : 0) +
      (brand != null ? 1 : 0) +
      (priceMin != null ? 1 : 0) +
      (priceMax != null ? 1 : 0);

  ProductFilter copyWith({
    String? q,
    Object? category = _keep,
    Object? brand = _keep,
    Object? priceMin = _keep,
    Object? priceMax = _keep,
  }) =>
      ProductFilter(
        q: q ?? this.q,
        category: category == _keep ? this.category : category as String?,
        brand: brand == _keep ? this.brand : brand as String?,
        priceMin: priceMin == _keep ? this.priceMin : priceMin as double?,
        priceMax: priceMax == _keep ? this.priceMax : priceMax as double?,
      );

  @override
  List<Object?> get props => [q, category, brand, priceMin, priceMax];
}

const _keep = Object();

class ProductListState extends Equatable {
  const ProductListState({
    this.status = ProductListStatus.loading,
    this.items = const [],
    this.filter = const ProductFilter(),
    this.categories = const [],
    this.brands = const [],
    this.error,
  });

  final ProductListStatus status;
  final List<Map<String, dynamic>> items;
  final ProductFilter filter;
  final List<String> categories;
  final List<String> brands;
  final String? error;

  ProductListState copyWith({
    ProductListStatus? status,
    List<Map<String, dynamic>>? items,
    ProductFilter? filter,
    List<String>? categories,
    List<String>? brands,
    String? error,
  }) =>
      ProductListState(
        status: status ?? this.status,
        items: items ?? this.items,
        filter: filter ?? this.filter,
        categories: categories ?? this.categories,
        brands: brands ?? this.brands,
        error: error,
      );

  @override
  List<Object?> get props => [status, items, filter, categories, brands, error];
}

class ProductListCubit extends Cubit<ProductListState> {
  ProductListCubit(this._repo) : super(const ProductListState()) {
    _loadFacets();
    load();
  }

  final ProductRepository _repo;

  Future<void> _loadFacets() async {
    try {
      final f = await _repo.facets();
      emit(state.copyWith(
        categories: ((f['categories'] as List?) ?? const []).map((e) => e.toString()).toList(),
        brands: ((f['brands'] as List?) ?? const []).map((e) => e.toString()).toList(),
      ));
    } catch (_) {}
  }

  Future<void> load([String? q]) async {
    final f = q != null ? state.filter.copyWith(q: q) : state.filter;
    emit(state.copyWith(status: ProductListStatus.loading, filter: f));
    try {
      final items = await _repo.list(
        q: f.q,
        category: f.category,
        brand: f.brand,
        priceMin: f.priceMin,
        priceMax: f.priceMax,
      );
      emit(state.copyWith(status: ProductListStatus.loaded, items: items));
    } catch (e) {
      emit(state.copyWith(status: ProductListStatus.error, error: apiErrorMessage(e)));
    }
  }

  void applyFilter(ProductFilter f) {
    emit(state.copyWith(filter: f));
    load();
  }

  void clearFilters() {
    emit(state.copyWith(filter: ProductFilter(q: state.filter.q)));
    load();
  }
}
