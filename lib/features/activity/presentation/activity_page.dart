import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/network/api_error.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/format.dart';
import '../../../core/widgets/hanio_ui.dart';
import '../../../l10n/l10n.dart';
import '../../auth/logic/auth_cubit.dart';
import '../../orders/orders_module.dart';
import '../../partners/partners_module.dart';
import '../../payments/payments_module.dart';
import '../../products/products_module.dart';
import '../../returns/returns_module.dart';
import '../../stock/stock_module.dart';
import '../../tasks/tasks_module.dart';
import '../../visits/visits_module.dart';
import '../data/activity_repository.dart';
import '../logic/activity_filter.dart';
import '../logic/activity_labels.dart';
import '../logic/activity_list_cubit.dart';
import '../logic/lifecycle_plan.dart';
import 'widgets/activity_filter_sheet.dart';
import 'widgets/lifecycle_actions.dart';

/// Islem gecmisi: tum modullerin islemleri tek listede (en yeni once), arama,
/// durum cipleri ve filtre paneli (modul, kullanici, partner, tarih). Satira
/// dokununca kaydin kendi detayi acilir; owner satir menusunden iptal eder,
/// yeniden aktif eder ya da kalici siler (onizleme + onay).
class ActivityPage extends StatelessWidget {
  const ActivityPage({super.key, this.initial = const ActivityFilter()});
  final ActivityFilter initial;

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) =>
          ActivityListCubit(ActivityRepository(), initial: initial)..load(),
      child: const Scaffold(body: _Body()),
    );
  }
}

class _Body extends StatelessWidget {
  const _Body();

  Future<void> _openFilter(BuildContext context) async {
    final cubit = context.read<ActivityListCubit>();
    List<Map<String, dynamic>> users = const [];
    try {
      users = await cubit.repository.users();
    } catch (e) {
      // Kullanici listesi gelmezse panel yine acilir (diger filtreler calisir);
      // hata kullaniciya gosterilir.
      if (context.mounted) {
        ScaffoldMessenger.maybeOf(context)
            ?.showSnackBar(SnackBar(content: Text(apiErrorMessage(e))));
      }
    }
    if (!context.mounted) return;
    final f = await showActivityFilter(context,
        current: cubit.state.filter,
        users: users,
        search: cubit.repository.searchPartners);
    if (f != null) cubit.setFilter(f);
  }

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<ActivityListCubit, ActivityListState>(
        builder: (context, s) {
      final cubit = context.read<ActivityListCubit>();
      final l = context.l10n;
      final owner =
          context.select((AuthCubit c) => c.state.user?.role) == 'owner';
      final f = s.filter;
      final children = <Widget>[
        const _SearchBox(),
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Expanded(
            child: HanioFilterChips(
              filters: [
                HanioFilter('', l.activityFilterAll),
                HanioFilter('active', l.activityFilterActive),
                HanioFilter('cancelled', l.activityFilterCancelled),
              ],
              selected: f.state,
              onSelect: cubit.setState,
            ),
          ),
          const SizedBox(width: 8),
          HanioButton(
            f.panelCount == 0
                ? l.activityFilterButton
                : l.activityFilterButtonCount(f.panelCount),
            key: const ValueKey('activity-filter'),
            icon: Icons.tune,
            tone: f.panelCount == 0 ? HanioTone.neutral : HanioTone.teal,
            onPressed: () => _openFilter(context),
          ),
        ]),
        if (!owner)
          Text(l.activityOwnerOnlyHint,
              style:
                  context.type.caption.copyWith(color: context.palette.ink3)),
      ];
      if (s.status == ActivityListStatus.loading && s.items.isEmpty) {
        children.add(const Padding(
            padding: EdgeInsets.all(32),
            child: Center(child: CircularProgressIndicator())));
      } else if (s.status == ActivityListStatus.error) {
        children.add(HanioError(message: s.error, onRetry: cubit.load));
      } else if (s.items.isEmpty && f.isFiltered) {
        children.add(HanioNoResults(onClear: cubit.clearAll));
      } else if (s.items.isEmpty) {
        children.add(HanioEmptyState(
          icon: Icons.history,
          title: l.activityEmptyTitle,
          subtitle: l.activityEmptySubtitle,
        ));
      } else {
        for (final m in s.items) {
          children.add(_Row(row: m, owner: owner));
        }
        children.add(HanioPager(
          page: s.page,
          pageSize: s.pageSize,
          total: s.total,
          onPage: (p) => cubit.load(page: p),
          noun: l.activityPagerNoun,
        ));
      }
      return RefreshIndicator(
          onRefresh: () => cubit.load(), child: HanioBody(children: children));
    });
  }
}

/// Kaydin kendi detayini, modulun nav extension'iyla acar.
void openActivityRecord(BuildContext context, Map<String, dynamic> row) {
  final id = '${row['id']}';
  switch (activityTarget('${row['module']}')) {
    case ActivityTarget.order:
      context.goOrderDetail(id);
    case ActivityTarget.payment:
      context.goPaymentDetail(id);
    case ActivityTarget.returnRecord:
      context.goReturnDetail(id);
    case ActivityTarget.receipt:
      context.goStockReceiptDetail(id);
    case ActivityTarget.count:
      context.goStockCountDetail(id);
    case ActivityTarget.movements:
      context.goStockMovements();
    case ActivityTarget.visit:
      context.goVisitDetail(id);
    case ActivityTarget.task:
      context.goTaskDetail(id);
    case ActivityTarget.partner:
      context.goPartnerDetail(id);
    case ActivityTarget.product:
      context.goProductDetail(id);
    case ActivityTarget.check:
      context.goCheckDetail(id);
    case ActivityTarget.cashAccounts:
      context.goCashAccounts();
    case ActivityTarget.none:
      break;
  }
}

class _Row extends StatefulWidget {
  const _Row({required this.row, required this.owner});
  final Map<String, dynamic> row;
  final bool owner;

  @override
  State<_Row> createState() => _RowState();
}

class _RowState extends State<_Row> {
  bool _busy = false;

  String get _label {
    final m = widget.row;
    final code = '${m['code'] ?? ''}';
    if (code.isNotEmpty) return code;
    final title = '${m['title'] ?? ''}';
    return title.isNotEmpty ? title : activityModuleLabel('${m['module']}');
  }

  Future<void> _act(String action) async {
    final cubit = context.read<ActivityListCubit>();
    setState(() => _busy = true);
    final ok = await runLifecycleAction(context,
        module: '${widget.row['module']}',
        id: '${widget.row['id']}',
        action: action,
        label: _label,
        repository: cubit.repository);
    if (!mounted) return;
    setState(() => _busy = false);
    if (ok) await cubit.load(silent: true);
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final m = widget.row;
    final module = '${m['module']}';
    final kind = '${m['kind'] ?? ''}';
    final status = '${m['status'] ?? ''}';
    final cancelled = m['state'] == 'cancelled';
    final amount = (m['amount'] as num?)?.toDouble();
    final cur = '${m['currency'] ?? ''}';
    final partner = '${m['partner_name'] ?? ''}';
    final title = '${m['title'] ?? ''}';
    final user = '${m['user_name'] ?? ''}';
    final acts = ActivityActions.of(m, owner: widget.owner);
    final head = [
      activityKindLabel(module, kind),
      if ('${m['code'] ?? ''}'.isNotEmpty) '${m['code']}',
    ].join(' · ');
    final sub = [
      if (partner.isNotEmpty && module != 'partner') partner,
      if (title.isNotEmpty) title,
    ].join(' · ');
    final meta = [
      dateTimeText(m['at']),
      if (user.isNotEmpty) user,
    ].join(' · ');
    final showAmount = amount != null &&
        cur.isNotEmpty &&
        module != 'partner' &&
        module != 'product';
    return HanioListCard(
      onTap: () => openActivityRecord(context, m),
      leading: HanioAvatar('', icon: _icon(module)),
      title: Text(head, maxLines: 1, overflow: TextOverflow.ellipsis),
      subtitle: Text(sub.isEmpty ? meta : sub,
          maxLines: 1, overflow: TextOverflow.ellipsis),
      trailing: HanioChip(activityStatusLabel(module, status),
          tone: cancelled
              ? HanioTone.danger
              : (status == 'draft' ? HanioTone.amber : HanioTone.teal)),
      footer: Row(children: [
        Expanded(
          child: Text(sub.isEmpty ? '' : meta,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: context.type.label
                  .copyWith(fontWeight: FontWeight.w400, color: p.ink3)),
        ),
        if (showAmount)
          Flexible(
            child: Text(money(amount, currency: cur),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: context.type.body.copyWith(
                    fontWeight: FontWeight.w800,
                    color: cancelled ? p.ink3 : p.onSurface,
                    decoration: cancelled ? TextDecoration.lineThrough : null)),
          ),
        if (acts.any)
          _busy
              ? const Padding(
                  padding: EdgeInsets.all(12),
                  child: SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(strokeWidth: 2)))
              : PopupMenuButton<String>(
                  key: ValueKey('activity-menu-${m['id']}'),
                  tooltip: context.l10n.activityActionsTooltip,
                  icon: const Icon(Icons.more_vert),
                  onSelected: _act,
                  itemBuilder: (_) => [
                    if (acts.cancel)
                      PopupMenuItem(
                          value: LifeAction.cancel,
                          child: Text(activityActionLabel(LifeAction.cancel))),
                    if (acts.reactivate)
                      PopupMenuItem(
                          value: LifeAction.reactivate,
                          child:
                              Text(activityActionLabel(LifeAction.reactivate))),
                    if (acts.delete)
                      PopupMenuItem(
                          value: LifeAction.delete,
                          child: Text(activityActionLabel(LifeAction.delete),
                              style: TextStyle(color: p.danger))),
                  ],
                ),
      ]),
    );
  }

  static IconData _icon(String module) => switch (module) {
        'order' => Icons.receipt_long_outlined,
        'payment' => Icons.account_balance_wallet_outlined,
        'return' => Icons.assignment_return_outlined,
        'receipt' => Icons.move_to_inbox_outlined,
        'count' => Icons.fact_check_outlined,
        'movement' => Icons.swap_vert,
        'visit' => Icons.location_on_outlined,
        'task' => Icons.task_alt,
        'partner' => Icons.people_outline,
        'product' => Icons.inventory_2_outlined,
        'check' => Icons.request_page_outlined,
        'transfer' => Icons.compare_arrows,
        _ => Icons.history,
      };
}

/// Kod, aciklama ya da partner adiyla arama (sunucuda `q`, 350 ms gecikmeli).
class _SearchBox extends StatefulWidget {
  const _SearchBox();

  @override
  State<_SearchBox> createState() => _SearchBoxState();
}

class _SearchBoxState extends State<_SearchBox> {
  final _c = TextEditingController();
  Timer? _debounce;

  @override
  void dispose() {
    _debounce?.cancel();
    _c.dispose();
    super.dispose();
  }

  void _changed(String v) {
    setState(() {});
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 350),
        () => context.read<ActivityListCubit>().setQuery(v));
  }

  @override
  Widget build(BuildContext context) {
    final q = context.select((ActivityListCubit c) => c.state.filter.query);
    if (q.isEmpty && _c.text.isNotEmpty && _debounce?.isActive != true) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) setState(_c.clear);
      });
    }
    return TextField(
      controller: _c,
      textInputAction: TextInputAction.search,
      onChanged: _changed,
      onSubmitted: (v) {
        _debounce?.cancel();
        context.read<ActivityListCubit>().setQuery(v);
      },
      decoration: InputDecoration(
        prefixIcon: const Icon(Icons.search),
        hintText: context.l10n.activitySearchHint,
        suffixIcon: _c.text.isEmpty
            ? null
            : IconButton(
                tooltip: context.l10n.activityClearSearch,
                icon: const Icon(Icons.close),
                onPressed: () {
                  _c.clear();
                  _changed('');
                },
              ),
      ),
    );
  }
}
