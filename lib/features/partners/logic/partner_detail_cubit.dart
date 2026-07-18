import 'package:bloc/bloc.dart';
import 'package:equatable/equatable.dart';

import '../../../core/network/api_error.dart';
import '../data/partner_repository.dart';

enum PartnerDetailStatus { loading, loaded, error }

class PartnerDetailState extends Equatable {
  const PartnerDetailState({
    this.status = PartnerDetailStatus.loading,
    this.partner = const {},
    this.ledger = const [],
    this.contacts = const [],
    this.error,
  });

  final PartnerDetailStatus status;
  final Map<String, dynamic> partner;
  final List<Map<String, dynamic>> ledger;
  final List<Map<String, dynamic>> contacts;
  final String? error;

  @override
  List<Object?> get props => [status, partner, ledger, contacts, error];
}

class PartnerDetailCubit extends Cubit<PartnerDetailState> {
  PartnerDetailCubit(this._repo, this.id) : super(const PartnerDetailState()) {
    load();
  }

  final PartnerRepository _repo;
  final String id;

  Future<void> load() async {
    emit(const PartnerDetailState(status: PartnerDetailStatus.loading));
    try {
      final partner = await _repo.detail(id);
      final ledger = await _repo.ledger(id);
      final contacts = await _repo.contacts(id);
      emit(PartnerDetailState(
          status: PartnerDetailStatus.loaded,
          partner: partner,
          ledger: ledger,
          contacts: contacts));
    } catch (e) {
      emit(PartnerDetailState(status: PartnerDetailStatus.error, error: apiErrorMessage(e)));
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
