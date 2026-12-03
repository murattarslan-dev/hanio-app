import 'package:bloc/bloc.dart';
import 'package:equatable/equatable.dart';

import '../../../core/network/api_error.dart';
import '../data/bundle_pricing.dart';
import '../data/bundle_repository.dart';

enum BundleDetailStatus { loading, loaded, error }

class BundleDetailState extends Equatable {
  const BundleDetailState({
    this.status = BundleDetailStatus.loading,
    this.bundle = const {},
    this.fx = const FxTable.empty(),
    this.error,
  });

  final BundleDetailStatus status;
  final Map<String, dynamic> bundle;
  final FxTable fx;
  final String? error;

  @override
  List<Object?> get props => [status, bundle, fx.toTry, fx.error, error];
}

class BundleDetailCubit extends Cubit<BundleDetailState> {
  BundleDetailCubit(this._repo, this.id) : super(const BundleDetailState()) {
    load();
  }

  final BundleRepository _repo;
  final String id;

  /// Yeniden yuklemede eldeki veri korunur (geri donuste ekran bosalmasin).
  Future<void> load() async {
    if (state.status != BundleDetailStatus.loaded) {
      emit(const BundleDetailState(status: BundleDetailStatus.loading));
    }
    try {
      final res = await Future.wait([_repo.detail(id), _repo.rates()]);
      if (isClosed) return;
      emit(BundleDetailState(
        status: BundleDetailStatus.loaded,
        bundle: res[0] as Map<String, dynamic>,
        fx: res[1] as FxTable,
      ));
    } catch (e) {
      if (!isClosed) {
        emit(BundleDetailState(
            status: BundleDetailStatus.error, error: apiErrorMessage(e)));
      }
    }
  }

  Future<String?> setActive(bool active) async {
    try {
      await _repo.setActive(id, active);
      await load();
      return null;
    } catch (e) {
      return apiErrorMessage(e);
    }
  }
}
