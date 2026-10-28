import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/network/api_error.dart';
import '../data/pdf_template.dart';
import '../data/template_repository.dart';

class TemplateState extends Equatable {
  const TemplateState({
    this.loading = true,
    this.saving = false,
    this.error,
    this.tpl,
    this.company = const {},
    this.dirty = false,
    this.savedAt,
  });

  final bool loading;
  final bool saving;
  final String? error;
  final PdfTemplate? tpl;
  final Map<String, dynamic> company;
  final bool dirty;

  /// Basarili kayittan sonra tetiklenen sayac; UI bunu dinleyip snackbar gosterir.
  final int? savedAt;

  TemplateState copyWith({
    bool? loading,
    bool? saving,
    String? error,
    bool clearError = false,
    PdfTemplate? tpl,
    Map<String, dynamic>? company,
    bool? dirty,
    int? savedAt,
  }) =>
      TemplateState(
        loading: loading ?? this.loading,
        saving: saving ?? this.saving,
        error: clearError ? null : (error ?? this.error),
        tpl: tpl ?? this.tpl,
        company: company ?? this.company,
        dirty: dirty ?? this.dirty,
        savedAt: savedAt ?? this.savedAt,
      );

  @override
  List<Object?> get props =>
      [loading, saving, error, tpl, company, dirty, savedAt];
}

class TemplateCubit extends Cubit<TemplateState> {
  TemplateCubit(this._repo) : super(const TemplateState());

  final TemplateRepository _repo;
  int _saveCount = 0;

  Future<void> load() async {
    emit(state.copyWith(loading: true, clearError: true));
    try {
      final company = await _repo.company();
      emit(state.copyWith(
        loading: false,
        company: company,
        tpl: TemplateRepository.templateOf(company),
        dirty: false,
      ));
    } catch (e) {
      emit(state.copyWith(loading: false, error: apiErrorMessage(e)));
    }
  }

  /// Yerel degisiklik — sunucuya gitmez, yalnizca onizlemeyi tazeler.
  void update(PdfTemplate next) => emit(state.copyWith(tpl: next, dirty: true));

  Future<void> save() async {
    final tpl = state.tpl;
    if (tpl == null || state.saving) return;
    emit(state.copyWith(saving: true, clearError: true));
    try {
      await _repo.save(tpl);
      _saveCount++;
      emit(state.copyWith(saving: false, dirty: false, savedAt: _saveCount));
    } catch (e) {
      emit(state.copyWith(saving: false, error: apiErrorMessage(e)));
    }
  }

  /// Gomulu varsayilana dondurur ve kaydeder.
  Future<void> resetToDefaults() async {
    if (state.saving) return;
    emit(state.copyWith(saving: true, clearError: true));
    try {
      await _repo.reset();
      _saveCount++;
      emit(state.copyWith(
        saving: false,
        tpl: PdfTemplate.defaults(),
        dirty: false,
        savedAt: _saveCount,
      ));
    } catch (e) {
      emit(state.copyWith(saving: false, error: apiErrorMessage(e)));
    }
  }
}
