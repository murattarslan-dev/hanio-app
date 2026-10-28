import 'package:bloc/bloc.dart';
import 'package:equatable/equatable.dart';

import '../../../core/network/api_error.dart';
import '../data/notification_item.dart';
import '../data/notification_repository.dart';

class NotificationPrefsState extends Equatable {
  const NotificationPrefsState(
      {this.loading = true,
      this.prefs = const [],
      this.saving = const {},
      this.error});

  final bool loading;
  final List<NotificationPref> prefs;
  final Set<String> saving; // kaydedilen turler
  final String? error;

  NotificationPrefsState copyWith(
          {bool? loading,
          List<NotificationPref>? prefs,
          Set<String>? saving,
          String? error}) =>
      NotificationPrefsState(
        loading: loading ?? this.loading,
        prefs: prefs ?? this.prefs,
        saving: saving ?? this.saving,
        error: error,
      );

  @override
  List<Object?> get props => [loading, prefs, saving, error];
}

class NotificationPrefsCubit extends Cubit<NotificationPrefsState> {
  NotificationPrefsCubit(this._repo) : super(const NotificationPrefsState()) {
    load();
  }

  final NotificationRepository _repo;

  Future<void> load() async {
    emit(state.copyWith(loading: true));
    try {
      emit(state.copyWith(loading: false, prefs: await _repo.prefs()));
    } catch (e) {
      emit(state.copyWith(loading: false, error: apiErrorMessage(e)));
    }
  }

  /// Iyimser gunceller; hata olursa eski degere doner ve mesaj dondurur.
  Future<String?> toggle(String kind, bool on) async {
    final before = state.prefs;
    emit(state.copyWith(
      prefs: [
        for (final p in before)
          p.kind == kind ? NotificationPref(kind: kind, pushEnabled: on) : p
      ],
      saving: {...state.saving, kind},
    ));
    try {
      final saved = await _repo
          .savePrefs([NotificationPref(kind: kind, pushEnabled: on)]);
      emit(state.copyWith(
          prefs: saved, saving: {...state.saving}..remove(kind)));
      return null;
    } catch (e) {
      emit(state.copyWith(
          prefs: before, saving: {...state.saving}..remove(kind)));
      return apiErrorMessage(e);
    }
  }
}
