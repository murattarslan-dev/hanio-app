import 'package:bloc/bloc.dart';
import 'package:equatable/equatable.dart';

import '../../../core/network/api_error.dart';
import '../data/partner_insights.dart';
import '../data/partner_overdue.dart';
import '../data/partner_repository.dart';

enum PartnerDetailStatus { loading, loaded, error }

class PartnerDetailState extends Equatable {
  const PartnerDetailState({
    this.status = PartnerDetailStatus.loading,
    this.partner = const {},
    this.contacts = const [],
    this.insights = PartnerInsights.empty,
    this.overdue = PartnerOverdue.empty,
    this.error,
  });

  final PartnerDetailStatus status;
  final Map<String, dynamic> partner;
  final List<Map<String, dynamic>> contacts;

  /// Ciro / odeme / urun / siparis kartlari — bkz. [PartnerRepository.insights].
  final PartnerInsights insights;

  /// Vadesi gecmis, odenmemis taksitler — bkz. [PartnerRepository.overdue].
  /// Basliktaki "Borçlu" rozeti ve "Vadesi Geçen Ödemeler" karti bunu okur.
  final PartnerOverdue overdue;
  final String? error;

  @override
  List<Object?> get props =>
      [status, partner, contacts, insights, overdue, error];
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
      final results = await Future.wait([
        _repo.contacts(id),
        _repo.insights(id),
        _repo.overdue(id),
      ]);
      emit(PartnerDetailState(
          status: PartnerDetailStatus.loaded,
          partner: partner,
          contacts: results[0] as List<Map<String, dynamic>>,
          insights: results[1] as PartnerInsights,
          overdue: results[2] as PartnerOverdue));
    } catch (e) {
      emit(PartnerDetailState(
          status: PartnerDetailStatus.error, error: apiErrorMessage(e)));
    }
  }

  /// Partner silinmez; pasife alinir (status=passive) ya da yeniden aktiflesir.
  Future<String?> setActive(bool active) async {
    try {
      await _repo.update(id, {'status': active ? 'active' : 'passive'});
      await load();
      return null;
    } catch (e) {
      return apiErrorMessage(e);
    }
  }
}
