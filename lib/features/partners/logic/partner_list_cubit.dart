import 'package:bloc/bloc.dart';
import 'package:equatable/equatable.dart';

import '../../../core/network/api_error.dart';
import '../data/partner_repository.dart';

enum PartnerListStatus { loading, loaded, error }

class PartnerListState extends Equatable {
  const PartnerListState({
    this.status = PartnerListStatus.loading,
    this.all = const [],
    this.filter = 'all', // all | customer | supplier
    this.error,
  });

  final PartnerListStatus status;
  final List<Map<String, dynamic>> all;
  final String filter;
  final String? error;

  List<Map<String, dynamic>> get filtered {
    switch (filter) {
      case 'customer':
        return all.where((m) => m['is_customer'] == true).toList();
      case 'supplier':
        return all.where((m) => m['is_supplier'] == true).toList();
      default:
        return all;
    }
  }

  @override
  List<Object?> get props => [status, all, filter, error];
}

class PartnerListCubit extends Cubit<PartnerListState> {
  PartnerListCubit(this._repo) : super(const PartnerListState()) {
    load();
  }

  final PartnerRepository _repo;

  Future<void> load([String? q]) async {
    emit(PartnerListState(status: PartnerListStatus.loading, filter: state.filter));
    try {
      final all = await _repo.list(q: q);
      emit(PartnerListState(status: PartnerListStatus.loaded, all: all, filter: state.filter));
    } catch (e) {
      emit(PartnerListState(
          status: PartnerListStatus.error, filter: state.filter, error: apiErrorMessage(e)));
    }
  }

  void setFilter(String f) {
    emit(PartnerListState(status: state.status, all: state.all, filter: f));
  }
}
