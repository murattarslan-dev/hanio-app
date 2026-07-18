import 'package:bloc/bloc.dart';
import 'package:equatable/equatable.dart';

import '../../../core/network/api_error.dart';
import '../data/product_repository.dart';

enum ProductListStatus { loading, loaded, error }

class ProductListState extends Equatable {
  const ProductListState({
    this.status = ProductListStatus.loading,
    this.items = const [],
    this.error,
  });

  final ProductListStatus status;
  final List<Map<String, dynamic>> items;
  final String? error;

  @override
  List<Object?> get props => [status, items, error];
}

class ProductListCubit extends Cubit<ProductListState> {
  ProductListCubit(this._repo) : super(const ProductListState()) {
    load();
  }

  final ProductRepository _repo;

  Future<void> load([String? q]) async {
    emit(const ProductListState(status: ProductListStatus.loading));
    try {
      final items = await _repo.list(q: q);
      emit(ProductListState(status: ProductListStatus.loaded, items: items));
    } catch (e) {
      emit(ProductListState(status: ProductListStatus.error, error: apiErrorMessage(e)));
    }
  }
}
