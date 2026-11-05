import 'package:bloc/bloc.dart';
import 'package:equatable/equatable.dart';

import '../../../core/network/api_error.dart';
import '../data/lead_repository.dart';

enum LeadDetailStatus { loading, loaded, error }

class LeadDetailState extends Equatable {
  const LeadDetailState({
    this.status = LeadDetailStatus.loading,
    this.lead = const {},
    this.error,
  });

  final LeadDetailStatus status;
  final Map<String, dynamic> lead;
  final String? error;

  @override
  List<Object?> get props => [status, lead, error];
}

class LeadDetailCubit extends Cubit<LeadDetailState> {
  LeadDetailCubit(this._repo, this.id) : super(const LeadDetailState()) {
    load();
  }

  final LeadRepository _repo;
  final String id;

  /// [silent]: veri varken spinner'a donmez; sessiz yenileme hatasi mevcut
  /// veriyi silmez.
  Future<void> load({bool silent = false}) async {
    final keep = silent && state.status == LeadDetailStatus.loaded;
    if (!keep) emit(const LeadDetailState(status: LeadDetailStatus.loading));
    try {
      final lead = await _repo.detail(id);
      if (isClosed) return;
      emit(LeadDetailState(status: LeadDetailStatus.loaded, lead: lead));
    } catch (e) {
      if (isClosed || keep) return;
      emit(LeadDetailState(
          status: LeadDetailStatus.error, error: apiErrorMessage(e)));
    }
  }

  Future<String?> setStatus(String status, {String? lostReason}) async {
    try {
      await _repo.setStatus(id, status, lostReason: lostReason);
      await load(silent: true);
      return null;
    } catch (e) {
      return apiErrorMessage(e);
    }
  }

  /// Basariliysa olusturulan partner id'sini dondurur.
  Future<({String? error, String? partnerId})> convert() async {
    try {
      final partner = await _repo.convert(id);
      await load(silent: true);
      return (error: null, partnerId: partner['id']?.toString());
    } catch (e) {
      return (error: apiErrorMessage(e), partnerId: null);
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
