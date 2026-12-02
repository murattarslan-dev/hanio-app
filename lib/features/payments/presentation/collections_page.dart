import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/network/api_error.dart';
import '../../../core/responsive/responsive_layout.dart';
import '../../../core/router/route_reload.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/format.dart';
import '../../../core/widgets/hanio_ui.dart';
import '../../partners/partners_module.dart';
import '../data/payment_repository.dart';
import '../logic/expense_math.dart' show ForecastEntry;
import '../logic/collection_rules.dart';
import '../logic/collections_cubit.dart';
import '../payments_module.dart';
import 'widgets/forecast_sheet.dart';
import 'widgets/inline_retry.dart';
import 'widgets/collection_card.dart';
import 'widgets/collection_notes_sheet.dart';
import '../../../l10n/l10n.dart';

/// Tahsilat takibi: vadesi gecen / yaklasan alacaklar, odeme sozleri ve
/// takip notlari. Tutarlar ve gecikme API'den gelir (GET /collections).
class CollectionsPage extends StatelessWidget {
  const CollectionsPage({super.key, this.repository});

  /// Verilmezse API'ye giden [PaymentRepository] (testte mock).
  final PaymentRepository? repository;

  @override
  Widget build(BuildContext context) {
    final repo = repository ?? PaymentRepository();
    return BlocProvider(
      create: (_) => CollectionsCubit(repo),
      child: RouteReloadListener(
        onReappear: (ctx) => ctx.read<CollectionsCubit>().load(),
        child: _View(repo: repo),
      ),
    );
  }
}

class _View extends StatefulWidget {
  const _View({required this.repo});
  final PaymentRepository repo;

  @override
  State<_View> createState() => _ViewState();
}

class _ViewState extends State<_View> {
  final _search = TextEditingController();
  Timer? _debounce;

  /// Duzenli tahsilat tahmini (kayit degil; toplamlara ve filtrelere girmez).
  List<ForecastEntry> _forecast = const [];

  /// Tahmin yuklenemediyse hata (bolum gizlenmez; "Tekrar dene").
  String? _forecastError;
  bool _forecastLoading = false;

  @override
  void initState() {
    super.initState();
    _loadForecast();
  }

  Future<void> _loadForecast() async {
    if (mounted) setState(() => _forecastLoading = true);
    try {
      final f = ForecastEntry.listOf(
          await widget.repo.forecast(days: 30, direction: 'in'));
      if (mounted) {
        setState(() {
          _forecast = f;
          _forecastError = null;
        });
      }
    } catch (e) {
      if (mounted) setState(() => _forecastError = apiErrorMessage(e));
    } finally {
      if (mounted) setState(() => _forecastLoading = false);
    }
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _search.dispose();
    super.dispose();
  }

  /// Yazarken ara (liste ekranindaki gibi gecikmeli); Enter hemen arar.
  void _onSearch(String v) {
    setState(() {});
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 350),
        () => context.read<CollectionsCubit>().setQuery(v.trim()));
  }

  void _clearFilters(CollectionsCubit cubit) {
    _debounce?.cancel();
    _search.clear();
    setState(() {});
    cubit.setQuery('');
    if (cubit.state.mine) cubit.setMine(false);
  }

  Future<void> _collect(Map<String, dynamic> it) async {
    final cubit = context.read<CollectionsCubit>();
    final ok = await context.pushNewPayment(customerId: '${it['customer_id']}');
    if (ok == true) cubit.load();
  }

  Future<void> _notes(Map<String, dynamic> it, {bool form = false}) async {
    final cubit = context.read<CollectionsCubit>();
    final changed = await showCollectionNotesSheet(context,
        repo: widget.repo,
        customerId: '${it['customer_id']}',
        customerName: (it['name'] ?? '').toString(),
        startWithForm: form);
    if (changed == true) cubit.load();
  }

  @override
  Widget build(BuildContext context) {
    final wide = isWide(context);
    return Scaffold(
      backgroundColor: Colors.transparent,
      body: BlocBuilder<CollectionsCubit, CollectionsState>(
        builder: (context, s) {
          final cubit = context.read<CollectionsCubit>();
          final header = <Widget>[
            _Totals(totals: s.totals),
            _filters(context, s, cubit),
          ];
          Widget body;
          if (s.status == CollectionsStatus.loading && s.items.isEmpty) {
            body = const Padding(
                padding: EdgeInsets.all(32),
                child: Center(child: CircularProgressIndicator()));
          } else if (s.status == CollectionsStatus.error) {
            body = HanioError(message: s.error, onRetry: cubit.load);
          } else if (s.items.isEmpty) {
            // Arama / "yalniz benim" aktifse temizleme onerilir.
            body = s.q.isNotEmpty || s.mine
                ? HanioNoResults(onClear: () => _clearFilters(cubit))
                : HanioEmptyState(
                    icon: Icons.task_alt,
                    title: context.l10n.paymentsCollectionsEmptyTitle,
                    subtitle: context.l10n.paymentsCollectionsEmptyHint);
          } else {
            final cards = [
              for (final it in s.items)
                CollectionCard(
                  key: ValueKey('col-${it['customer_id']}'),
                  item: it,
                  onOpen: () => _notes(it),
                  onNote: () => _notes(it, form: true),
                  onCollect: () => _collect(it),
                  onPartner: () =>
                      context.goPartnerDetail('${it['customer_id']}'),
                ),
            ];
            body = wide
                ? LayoutBuilder(builder: (context, box) {
                    // Esit genislikte sutunlar (kart >= ~420px); sabit 460px
                    // kartlar dar pencerede tek sutunda yarim kaliyordu.
                    final cols = (box.maxWidth / 420).floor().clamp(1, 4);
                    final w = (box.maxWidth - 12 * (cols - 1)) / cols;
                    return Wrap(spacing: 12, runSpacing: 12, children: [
                      for (final c in cards) SizedBox(width: w, child: c)
                    ]);
                  })
                : Column(children: [
                    for (final c in cards)
                      Padding(
                          padding: const EdgeInsets.only(bottom: 12), child: c)
                  ]);
          }
          // Asagi cekip yenileme: alacaklar ve tahmin birlikte.
          return RefreshIndicator(
            onRefresh: () => Future.wait([cubit.load(), _loadForecast()]),
            child: HanioBody(children: [
              ...header,
              // Gercek alacaklar once; tahmin (kayit degil) en altta ayri kartta.
              body,
              if (_forecastError != null)
                InlineRetry(
                  key: const ValueKey('collections-forecast-error'),
                  message: context.l10n
                      .paymentsCollectionsForecastError('$_forecastError'),
                  busy: _forecastLoading,
                  onRetry: _loadForecast,
                )
              else if (_forecast.isNotEmpty)
                _ForecastIncoming(
                  items: _forecast,
                  onOpen: (f) async {
                    final changed = await showForecastSheet(context, f.toJson(),
                        repository: widget.repo, onRestored: () {
                      if (mounted) _loadForecast();
                    });
                    if (changed && mounted) _loadForecast();
                  },
                ),
            ]),
          );
        },
      ),
    );
  }

  Widget _filters(
      BuildContext context, CollectionsState s, CollectionsCubit cubit) {
    final p = context.palette;
    final aging = agingBuckets.any((b) => b.$2 == s.bucket);
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      TextField(
        controller: _search,
        textInputAction: TextInputAction.search,
        onChanged: _onSearch,
        onSubmitted: (v) {
          _debounce?.cancel();
          cubit.setQuery(v.trim());
        },
        decoration: InputDecoration(
          isDense: true,
          hintText: context.l10n.paymentsCollectionsSearchHint,
          prefixIcon: const Icon(Icons.search),
          suffixIcon: s.q.isEmpty && _search.text.isEmpty
              ? null
              : IconButton(
                  tooltip: context.l10n.paymentsClearSearch,
                  icon: const Icon(Icons.close),
                  onPressed: () {
                    _debounce?.cancel();
                    _search.clear();
                    setState(() {});
                    cubit.setQuery('');
                  }),
        ),
      ),
      const SizedBox(height: 10),
      HanioFilterChips(
        filters: [for (final b in collectionBuckets) HanioFilter(b.$2, b.$1)],
        selected: aging ? 'overdue' : s.bucket,
        onSelect: cubit.setBucket,
      ),
      if (s.bucket == 'overdue' || aging) ...[
        const SizedBox(height: 8),
        Wrap(spacing: 8, children: [
          for (final b in agingBuckets)
            ChoiceChip(
              label: Text(b.$1),
              selected: s.bucket == b.$2,
              onSelected: (on) => cubit.setBucket(on ? b.$2 : 'overdue'),
            ),
        ]),
      ],
      Row(children: [
        Switch(
            key: const ValueKey('mine'),
            value: s.mine,
            onChanged: cubit.setMine),
        const SizedBox(width: 6),
        Expanded(
          child: Text(context.l10n.paymentsCollectionsMine,
              style: TextStyle(color: p.ink2)),
        ),
      ]),
    ]);
  }
}

class _Totals extends StatelessWidget {
  const _Totals({required this.totals});
  final Map<String, dynamic> totals;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    int i(String k) => (totals[k] as num?)?.toInt() ?? 0;
    final late = i('late_promises');
    return HanioKpiGrid(tiles: [
      HanioKpiTile(
          label: context.l10n.paymentsCollOverdue,
          value: money(totals['overdue_amount'], currency: 'TRY'),
          valueColor: p.danger),
      HanioKpiTile(
          label: context.l10n.paymentsCollDueWeek,
          value: money(totals['due_week_amount'], currency: 'TRY')),
      HanioKpiTile(
          label: context.l10n.paymentsCollectionsCustomers,
          value: '${i('customers')}'),
      HanioKpiTile(
          label: context.l10n.paymentsCollectionsPromises,
          value: '${i('promises_today')} / $late',
          valueColor: late > 0 ? p.danger : null),
    ]);
  }
}

/// Tahmini duzenli tahsilatlar (son 6 aydan). Acik alacak degildir: ustteki
/// toplamlara, gecikme dilimlerine ve hatirlatmalara girmez.
class _ForecastIncoming extends StatelessWidget {
  const _ForecastIncoming({required this.items, required this.onOpen});
  final List<ForecastEntry> items;
  final void Function(ForecastEntry) onOpen;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return HanioSectionCard(
      key: const ValueKey('collections-forecast'),
      label: context.l10n.paymentsCollectionsForecastTitle,
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(context.l10n.paymentsCollectionsForecastHint,
            style: context.type.label),
        const SizedBox(height: 6),
        for (final f in items)
          InkWell(
            key: ValueKey('collections-forecast-${f.key}'),
            onTap: () => onOpen(f),
            borderRadius: BorderRadius.circular(8),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Row(children: [
                HanioChip(context.l10n.paymentsForecastChip,
                    tone: HanioTone.amber, icon: Icons.auto_graph),
                const SizedBox(width: 8),
                Expanded(
                  child: Text('${f.shortDate} · ${f.label}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: context.type.bodySm.copyWith(color: p.onSurface)),
                ),
                const SizedBox(width: 8),
                // Uzun tutar dar ekranda tasmasin: kuculur.
                Flexible(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerRight,
                    child: Text('≈ ${money(f.amount, currency: 'TRY')}',
                        style: context.type.bodySm.copyWith(
                          fontStyle: FontStyle.italic,
                          fontWeight: FontWeight.w700,
                        )),
                  ),
                ),
              ]),
            ),
          ),
      ]),
    );
  }
}
