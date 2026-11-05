import 'package:bloc/bloc.dart';
import 'package:equatable/equatable.dart';

import '../../../core/network/api_error.dart';
import '../data/product_repository.dart';

enum ProductListStatus { loading, loaded, error }

class ProductFilter extends Equatable {
  const ProductFilter(
      {this.q = '',
      this.category,
      this.brand,
      this.priceMin,
      this.priceMax,
      this.lowStock = false});
  final String q;

  /// Kritik stok: en az bir depoda kritik seviyedeki urunler (API `low_stock=1`).
  final bool lowStock;
  final String? category;
  final String? brand;
  final double? priceMin;
  final double? priceMax;

  /// Arama ya da filtre aktif mi (bos liste "Sonuç yok" mu, "Henüz ürün yok" mu).
  bool get any => q.isNotEmpty || activeCount > 0;

  int get activeCount =>
      (category != null ? 1 : 0) +
      (brand != null ? 1 : 0) +
      (priceMin != null ? 1 : 0) +
      (priceMax != null ? 1 : 0) +
      (lowStock ? 1 : 0);

  ProductFilter copyWith({
    String? q,
    Object? category = _keep,
    Object? brand = _keep,
    Object? priceMin = _keep,
    Object? priceMax = _keep,
    bool? lowStock,
  }) =>
      ProductFilter(
        q: q ?? this.q,
        category: category == _keep ? this.category : category as String?,
        brand: brand == _keep ? this.brand : brand as String?,
        priceMin: priceMin == _keep ? this.priceMin : priceMin as double?,
        priceMax: priceMax == _keep ? this.priceMax : priceMax as double?,
        lowStock: lowStock ?? this.lowStock,
      );

  @override
  List<Object?> get props => [q, category, brand, priceMin, priceMax, lowStock];
}

const _keep = Object();

class ProductListState extends Equatable {
  const ProductListState({
    this.status = ProductListStatus.loading,
    this.items = const [],
    this.filter = const ProductFilter(),
    this.categories = const [],
    this.brands = const [],
    this.page = 1,
    this.pageSize = 20,
    this.total = 0,
    this.error,
  });

  final ProductListStatus status;
  final List<Map<String, dynamic>> items;
  final ProductFilter filter;
  final List<String> categories;
  final List<String> brands;
  final int page;
  final int pageSize;
  final int total;
  final String? error;

  int get totalPages => total <= 0 ? 1 : ((total + pageSize - 1) ~/ pageSize);

  ProductListState copyWith({
    ProductListStatus? status,
    List<Map<String, dynamic>>? items,
    ProductFilter? filter,
    List<String>? categories,
    List<String>? brands,
    int? page,
    int? total,
    String? error,
  }) =>
      ProductListState(
        status: status ?? this.status,
        items: items ?? this.items,
        filter: filter ?? this.filter,
        categories: categories ?? this.categories,
        brands: brands ?? this.brands,
        page: page ?? this.page,
        pageSize: pageSize,
        total: total ?? this.total,
        error: error,
      );

  @override
  List<Object?> get props =>
      [status, items, filter, categories, brands, page, pageSize, total, error];
}

class ProductListCubit extends Cubit<ProductListState> {
  ProductListCubit(this._repo, {ProductFilter filter = const ProductFilter()})
      : super(ProductListState(filter: filter)) {
    _loadFacets();
    load();
  }

  final ProductRepository _repo;

  Future<void> _loadFacets() async {
    try {
      final f = await _repo.facets();
      emit(state.copyWith(
        categories: ((f['categories'] as List?) ?? const [])
            .map((e) => e.toString())
            .toList(),
        brands: ((f['brands'] as List?) ?? const [])
            .map((e) => e.toString())
            .toList(),
      ));
    } catch (_) {}
  }

  /// [silent]: aksiyon/geri donus sonrasi yenileme; veri varken yukleme
  /// durumuna gecilmez (liste yerinde kalir).
  Future<void> load({bool silent = false}) async {
    final f = state.filter;
    if (!(silent && state.status == ProductListStatus.loaded)) {
      emit(state.copyWith(status: ProductListStatus.loading));
    }
    try {
      final r = await _repo.listPaged(
        q: f.q,
        category: f.category,
        brand: f.brand,
        priceMin: f.priceMin,
        priceMax: f.priceMax,
        lowStock: f.lowStock,
        page: state.page,
        limit: state.pageSize,
      );
      if (isClosed) return;
      emit(state.copyWith(
          status: ProductListStatus.loaded, items: r.items, total: r.total));
    } catch (e) {
      if (isClosed) return;
      emit(state.copyWith(
          status: ProductListStatus.error, error: apiErrorMessage(e)));
    }
  }

  /// Arama metni (sunucuda); ilk sayfaya doner.
  void search(String q) {
    emit(state.copyWith(filter: state.filter.copyWith(q: q.trim()), page: 1));
    load();
  }

  /// Arama dahil tum filtreleri temizler ("Sonuç yok" eylemi).
  void clearAll() {
    emit(state.copyWith(filter: const ProductFilter(), page: 1));
    load();
  }

  void applyFilter(ProductFilter f) {
    emit(state.copyWith(filter: f, page: 1));
    load();
  }

  /// "Kritik stok" hizli filtresini acar/kapatir.
  void toggleLowStock() =>
      applyFilter(state.filter.copyWith(lowStock: !state.filter.lowStock));

  void clearFilters() {
    emit(state.copyWith(filter: ProductFilter(q: state.filter.q), page: 1));
    load();
  }

  void setPage(int p) {
    if (p < 1 || p > state.totalPages || p == state.page) return;
    emit(state.copyWith(page: p));
    load();
  }
}
