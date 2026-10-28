import 'package:bloc/bloc.dart';
import 'package:equatable/equatable.dart';

import '../../../core/network/api_error.dart';
import '../../../core/network/crud_api.dart';

enum CrudStatus { loading, loaded, error }

class CrudState extends Equatable {
  const CrudState(
      {this.status = CrudStatus.loading, this.items = const [], this.error});

  final CrudStatus status;
  final List<Map<String, dynamic>> items;
  final String? error;

  @override
  List<Object?> get props => [status, items, error];
}

class CrudCubit extends Cubit<CrudState> {
  CrudCubit(this._api) : super(const CrudState()) {
    load();
  }

  final CrudApi _api;
  String _q = '';

  Future<void> load([String? q]) async {
    if (q != null) _q = q;
    emit(const CrudState(status: CrudStatus.loading));
    try {
      final items = await _api.list(q: _q);
      emit(CrudState(status: CrudStatus.loaded, items: items));
    } catch (e) {
      emit(CrudState(status: CrudStatus.error, error: apiErrorMessage(e)));
    }
  }

  /// null = basarili, aksi halde hata mesaji.
  Future<String?> save(Map<String, dynamic> body, {String? id}) async {
    try {
      if (id == null) {
        await _api.create(body);
      } else {
        await _api.update(id, body);
      }
      await load();
      return null;
    } catch (e) {
      return apiErrorMessage(e);
    }
  }

  Future<String?> remove(String id) async {
    try {
      await _api.delete(id);
      await load();
      return null;
    } catch (e) {
      return apiErrorMessage(e);
    }
  }
}
