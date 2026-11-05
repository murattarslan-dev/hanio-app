import 'dart:async';

import 'package:bloc/bloc.dart';
import 'package:equatable/equatable.dart';

import '../../../core/network/api_error.dart';
import '../../../l10n/l10n.dart';
import '../data/dashboard_repository.dart';
import 'kpi_layout.dart';

enum DashboardStatus { loading, loaded, error }

/// Header'daki ozet rakamlar icin her zaman cekilen metrikler.
const kHeaderKpiKeys = ['sales.revenue', 'finance.collected', 'tasks.overdue'];

class DashboardState extends Equatable {
  const DashboardState({
    this.status = DashboardStatus.loading,
    this.period = 'month', // today | month | year
    this.layout = kDefaultKpiLayout,
    this.metrics = const {},
    this.rates = const [],
    this.ratesFailed = false,
    this.editing = false,
    this.fetching = false,
    this.error,
  });

  final DashboardStatus status;
  final String period;
  final List<KpiSlot> layout;

  /// Metrik anahtari -> veri (yalniz gecerli donem icin).
  final Map<String, dynamic> metrics;
  final List rates;

  /// Kurlar alinamadi: header "Kur alinamadi" + tekrar dene gosterir.
  final bool ratesFailed;
  final bool editing;

  /// Metrikler arka planda yenileniyor (eldeki veri gosterilmeye devam eder).
  final bool fetching;
  final String? error;

  Map<String, dynamic>? metric(String key) {
    final v = metrics[key];
    return v is Map ? Map<String, dynamic>.from(v) : null;
  }

  DashboardState copyWith({
    DashboardStatus? status,
    String? period,
    List<KpiSlot>? layout,
    Map<String, dynamic>? metrics,
    List? rates,
    bool? ratesFailed,
    bool? editing,
    bool? fetching,
    String? error,
  }) =>
      DashboardState(
        status: status ?? this.status,
        period: period ?? this.period,
        layout: layout ?? this.layout,
        metrics: metrics ?? this.metrics,
        rates: rates ?? this.rates,
        ratesFailed: ratesFailed ?? this.ratesFailed,
        editing: editing ?? this.editing,
        fetching: fetching ?? this.fetching,
        error: error,
      );

  @override
  List<Object?> get props => [
        status,
        period,
        layout,
        metrics,
        rates,
        ratesFailed,
        editing,
        fetching,
        error
      ];
}

class DashboardCubit extends Cubit<DashboardState> {
  DashboardCubit(this._repo, {required this.allowedSizes, bool autoLoad = true})
      : super(const DashboardState()) {
    if (autoLoad) load();
  }

  final DashboardRepository _repo;

  /// Katalogdaki kartlar: id -> desteklenen boyutlar (duzen dogrulamasi).
  final Map<String, List<KpiSize>> allowedSizes;

  Timer? _saveTimer;
  bool _dirty = false;
  int _fetchSeq = 0;

  List<String> _keysFor(List<KpiSlot> layout) =>
      {...kHeaderKpiKeys, ...layout.map((s) => s.id)}.toList();

  Future<void> load() async {
    emit(state.copyWith(
        status: state.metrics.isEmpty ? DashboardStatus.loading : state.status,
        fetching: true));
    // Once cihazdaki duzen (hizli), sonra sunucudaki (kaynak).
    final cached = await _repo.cachedLayout();
    if (cached != null && !state.editing) {
      emit(state.copyWith(layout: sanitizeKpiLayout(cached, allowedSizes)));
    }
    try {
      final remote = await _repo.layout();
      if (!state.editing) {
        final layout = remote == null
            ? kDefaultKpiLayout
            : sanitizeKpiLayout(remote, allowedSizes);
        emit(state.copyWith(layout: layout));
        unawaited(_repo.cacheLayout(layout));
      }
    } catch (_) {
      // Duzen alinamazsa eldeki (onbellek / varsayilan) duzenle devam.
    }
    unawaited(_loadRates());
    await _fetch(_keysFor(state.layout), replace: true);
  }

  Future<void> _loadRates() async {
    try {
      final r = await _repo.rates();
      if (!isClosed) emit(state.copyWith(rates: r, ratesFailed: false));
    } catch (_) {
      // Kur hatasi header'da "Kur alinamadi" olarak gorunur (retryRates).
      if (!isClosed) emit(state.copyWith(ratesFailed: true));
    }
  }

  /// Header'daki kurlari yeniden dener.
  Future<void> retryRates() => _loadRates();

  /// [keys] metriklerini ceker. replace: donem degisti, eski veriyi at.
  Future<void> _fetch(List<String> keys, {bool replace = false}) async {
    if (keys.isEmpty) return;
    final seq = ++_fetchSeq;
    final period = state.period;
    emit(state.copyWith(fetching: true));
    try {
      final m = await _repo.metrics(keys, period: period);
      if (period != state.period || (replace && seq != _fetchSeq)) return;
      emit(state.copyWith(
        status: DashboardStatus.loaded,
        metrics: replace ? m : {...state.metrics, ...m},
        fetching: false,
      ));
    } catch (e) {
      if (seq != _fetchSeq) return;
      emit(state.copyWith(
        status: state.metrics.isEmpty
            ? DashboardStatus.error
            : DashboardStatus.loaded,
        fetching: false,
        error: apiErrorMessage(e),
      ));
    }
  }

  void setPeriod(String period) {
    if (period == state.period) return;
    emit(state.copyWith(period: period));
    _fetch(_keysFor(state.layout), replace: true);
  }

  /// Palet acilinca: henuz cekilmemis tum kartlarin verisi (onizleme icin).
  Future<void> ensureMetrics(Iterable<String> keys) =>
      _fetch(keys.where((k) => !state.metrics.containsKey(k)).toList());

  // ------------------------------------------------------------ duzenleme

  void setEditing(bool v) {
    emit(state.copyWith(editing: v));
    if (!v) _flushSave();
  }

  void addCard(KpiSlot slot) {
    if (state.layout.any((s) => s.id == slot.id)) return;
    _setLayout(addKpiSlot(state.layout, slot));
    if (!state.metrics.containsKey(slot.id)) _fetch([slot.id]);
  }

  void removeCard(String id) => _setLayout(removeKpiSlot(state.layout, id));

  /// Kaldirmayi geri alma ("Geri al"): onceki duzeni geri yukler.
  void restoreLayout(List<KpiSlot> layout) {
    _setLayout(layout);
    ensureMetrics(layout.map((s) => s.id));
  }

  void moveCard(int from, int to) =>
      _setLayout(moveKpiSlot(state.layout, from, to));

  void cycleSize(String id) =>
      _setLayout(cycleKpiSize(state.layout, id, allowedSizes[id] ?? const []));

  void resetLayout() {
    _setLayout(kDefaultKpiLayout);
    ensureMetrics(kDefaultKpiLayout.map((s) => s.id));
  }

  void _setLayout(List<KpiSlot> layout) {
    if (identical(layout, state.layout)) return;
    emit(state.copyWith(layout: layout));
    unawaited(_repo.cacheLayout(layout));
    _dirty = true;
    _saveTimer?.cancel();
    _saveTimer = Timer(const Duration(milliseconds: 800), _flushSave);
  }

  /// Bekleyen duzen degisikligini API'ye yazar (art arda degisiklikler tek istek).
  Future<void> _flushSave() async {
    _saveTimer?.cancel();
    _saveTimer = null;
    if (!_dirty) return;
    _dirty = false;
    try {
      await _repo.saveLayout(state.layout);
    } catch (e) {
      _dirty = true;
      if (!isClosed) {
        emit(state.copyWith(
            error: l10nCurrent.dashboardLayoutSaveError(apiErrorMessage(e))));
      }
    }
  }

  @override
  Future<void> close() async {
    await _flushSave();
    return super.close();
  }
}
