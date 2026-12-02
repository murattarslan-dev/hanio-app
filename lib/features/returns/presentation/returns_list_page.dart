import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/utils/format.dart';
import '../../../core/widgets/hanio_ui.dart';
import '../data/return_repository.dart';
import '../logic/return_list_cubit.dart';
import '../logic/return_math.dart' show returnLabel;
import '../returns_module.dart';
import '../../../l10n/l10n.dart';

/// Iade ve degisim kayitlari. Ustte hizli eylemler (iade, degisim, barkod).
class ReturnsListPage extends StatelessWidget {
  const ReturnsListPage({super.key, this.repository});
  final ReturnRepository? repository;

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => ReturnListCubit(repository ?? ReturnRepository())..load(),
      child: const Scaffold(body: _Body()),
    );
  }
}

class _Body extends StatelessWidget {
  const _Body();

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<ReturnListCubit, ReturnListState>(builder: (context, s) {
      final cubit = context.read<ReturnListCubit>();
      final l = context.l10n;
      final children = <Widget>[
        Wrap(spacing: 8, runSpacing: 8, children: [
          HanioButton(l.returnsCreateReturn,
              icon: Icons.assignment_return_outlined,
              onPressed: () => context.goNewReturn()),
          HanioButton(l.returnsEnterExchange,
              icon: Icons.swap_horiz,
              tone: HanioTone.neutral,
              onPressed: () => context.goNewExchange()),
          HanioButton(l.returnsScanBarcode,
              icon: Icons.qr_code_scanner,
              tone: HanioTone.neutral,
              onPressed: () => context.goScan()),
        ]),
        const _SearchBox(),
        HanioFilterChips(
          filters: [
            HanioFilter('', l.returnsFilterAll),
            HanioFilter('return', l.returnsFilterReturn),
            HanioFilter('exchange', l.returnsFilterExchange),
            HanioFilter('purchase', l.returnsFilterPurchase),
            HanioFilter('cancelled', l.returnsFilterCancelled),
          ],
          selected: s.filter,
          onSelect: cubit.setFilter,
        ),
      ];
      if (s.status == ReturnListStatus.loading && s.items.isEmpty) {
        children.add(const Padding(
            padding: EdgeInsets.all(32),
            child: Center(child: CircularProgressIndicator())));
      } else if (s.status == ReturnListStatus.error) {
        children.add(HanioError(message: s.error, onRetry: cubit.load));
      } else if (s.items.isEmpty &&
          (s.filter.isNotEmpty || s.query.isNotEmpty)) {
        children.add(HanioNoResults(onClear: cubit.clearAll));
      } else if (s.items.isEmpty) {
        children.add(HanioEmptyState(
          icon: Icons.assignment_return_outlined,
          title: l.returnsEmptyTitle,
          subtitle: l.returnsEmptySubtitle,
          action: HanioButton(l.returnsCreateReturn,
              icon: Icons.add, onPressed: () => context.goNewReturn()),
        ));
      } else {
        for (final m in s.items) {
          children.add(_card(context, m, s.names));
        }
        children.add(HanioPager(
          page: s.page,
          pageSize: s.pageSize,
          total: s.total,
          onPage: (p) => cubit.load(page: p),
          noun: l.returnsPagerNoun,
        ));
      }
      return RefreshIndicator(
          onRefresh: () => cubit.load(), child: HanioBody(children: children));
    });
  }

  Widget _card(
      BuildContext context, Map<String, dynamic> m, Map<String, String> names) {
    final p = context.palette;
    final l = context.l10n;
    final kind = (m['kind'] ?? '').toString();
    final cur = (m['currency'] ?? '').toString();
    final net = (m['net_amount'] as num?)?.toDouble() ?? 0;
    final items = (m['items'] as List?) ?? const [];
    final inQty = items.where((e) => e['direction'] != 'out').length;
    final outQty = items.length - inQty;
    final date = dayText(m['return_date']);
    final purchase = m['direction'] == 'purchase';
    final cancelled = m['status'] == 'cancelled';
    final name = '${m['customer_name'] ?? ''}'.isNotEmpty
        ? '${m['customer_name']}'
        : names['${m['customer_id']}'];
    // Satis iadesi ciroyu dusurur (-), degisim farki musteri oderse (+). Alis
    // iadesinde tutar tedarikciden alacagimizdir (isaretsiz).
    final amount = purchase
        ? money(net.abs(), currency: cur)
        : (net > 0
            ? '+${money(net, currency: cur)}'
            : money(net, currency: cur));
    final color = cancelled
        ? p.ink3
        : (purchase ? p.ink2 : (net > 0 ? p.accentInk : p.danger));
    return HanioListCard(
      onTap: () => context.goReturnDetail('${m['id']}'),
      leading: HanioAvatar('',
          icon: kind == 'exchange'
              ? Icons.swap_horiz
              : (purchase
                  ? Icons.north_east
                  : Icons.assignment_return_outlined)),
      title: Text(name ?? (purchase ? l.returnsSupplier : l.returnsCustomer),
          maxLines: 1, overflow: TextOverflow.ellipsis),
      subtitle: Text('${m['code'] ?? ''} · $date', maxLines: 1),
      trailing: cancelled
          ? HanioChip(l.returnsCancelledChip, tone: HanioTone.danger)
          : HanioChip(returnLabel(m),
              tone: kind == 'exchange'
                  ? HanioTone.amber
                  : (purchase ? HanioTone.neutral : HanioTone.teal)),
      footer: Row(children: [
        Expanded(
          child: Text(
            kind == 'exchange'
                ? l.returnsCardExchange(inQty, outQty)
                : (purchase
                    ? l.returnsCardPurchase(inQty)
                    : l.returnsCardReturn(inQty)),
            style: context.type.label
                .copyWith(fontWeight: FontWeight.w400, color: p.ink3),
          ),
        ),
        Text(
          amount,
          style: context.type.body.copyWith(
              fontWeight: FontWeight.w800,
              color: color,
              decoration: cancelled ? TextDecoration.lineThrough : null),
        ),
      ]),
    );
  }
}

/// Iade kodu ya da musteri adiyla arama (sunucuda `q`, 350 ms gecikmeli).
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
        () => context.read<ReturnListCubit>().setQuery(v));
  }

  @override
  Widget build(BuildContext context) {
    // "Filtreleri temizle" aramayi da sifirlarsa kutu da bosalsin.
    final q = context.select((ReturnListCubit c) => c.state.query);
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
        context.read<ReturnListCubit>().setQuery(v);
      },
      decoration: InputDecoration(
        prefixIcon: const Icon(Icons.search),
        hintText: context.l10n.returnsSearchHint,
        suffixIcon: _c.text.isEmpty
            ? null
            : IconButton(
                tooltip: context.l10n.returnsClearSearch,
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
