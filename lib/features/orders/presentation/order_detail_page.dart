import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/network/api_error.dart';
import '../../../core/responsive/responsive_layout.dart' show isWide;
import '../../../core/router/route_reload.dart';
import '../../../core/shell/shell_actions.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/format.dart';
import '../../../core/widgets/confirm_dialog.dart';
import '../../../core/widgets/hanio_ui.dart';
import '../../../core/widgets/page_action_bar.dart';
import '../../../core/widgets/expired_lot_confirm.dart';
import '../../../l10n/l10n.dart';
import '../../activity/activity_module.dart';
import '../../bundles/bundles_module.dart';
import '../../documents/documents_module.dart';
import '../../payments/payments_module.dart';
import '../../returns/returns_module.dart';
import '../../signing/signing_module.dart';
import '../data/cost_update_repository.dart';
import '../data/order_repository.dart';
import '../logic/order_detail_cubit.dart';
import '../orders_module.dart';
import 'order_summary_page.dart';
import '../logic/order_payability.dart';
import '../logic/cost_updates.dart';
import '../logic/quote_cleanup.dart';
import '../logic/quote_options.dart';
import 'order_labels.dart';
import 'widgets/cost_update_sheet.dart';
import 'widgets/deliver_dialog.dart';
import 'widgets/quote_select_dialog.dart';
import 'widgets/share_document_sheet.dart';

class OrderDetailPage extends StatelessWidget {
  const OrderDetailPage({super.key, required this.id, this.repository});
  final String id;

  /// Testlerde sahte depo verilir; bos ise `OrderRepository()`.
  final OrderRepository? repository;

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => OrderDetailCubit(repository ?? OrderRepository(), id),
      child: RouteReloadListener(
        onReappear: (ctx) => ctx.read<OrderDetailCubit>().load(silent: true),
        child: _DetailView(id: id, repository: repository),
      ),
    );
  }
}

class _DetailView extends StatefulWidget {
  const _DetailView({required this.id, this.repository});
  final String id;
  final OrderRepository? repository;

  @override
  State<_DetailView> createState() => _DetailViewState();
}

class _DetailViewState extends State<_DetailView> {
  String get id => widget.id;

  /// Durum degisikligi / teslimat hazirligi surerken aksiyonlar kilitli
  /// (cift gonderim olmasin) ve ustte ilerleme cubugu gorunur.
  bool _busy = false;

  /// [run] surerken sayfayi mesgul isaretler.
  Future<T> _withBusy<T>(Future<T> Function() run) async {
    setState(() => _busy = true);
    try {
      return await run();
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _snack(String m) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(m)));

  /// "Alisverisi Onayla": satis teklifi yalniz imzayla onaylanir (uzaktan
  /// imza linki ya da islak imzali belge). Alis siparisi dogrudan onaylanir.
  Future<void> _approve(BuildContext context, Map<String, dynamic> o) async {
    if ((o['direction'] ?? '') == 'purchase') {
      return _setStatus(context, o, 'confirmed');
    }
    final cubit = context.read<OrderDetailCubit>();
    final changed = await showApprovalSheet(context,
        order: o,
        contact: cubit.state.contact,
        customerName: cubit.state.customerName);
    if (changed == true && context.mounted) cubit.load(silent: true);
  }

  /// Imza karti: taslakta imza sureci, sonrasinda (onayli, teslim edilmis,
  /// iptal) imzali belgeler. Kart talep yoksa kendini gizler.
  Widget _signatureCard(BuildContext context, Map<String, dynamic> o) =>
      SignatureStatusCard(
        // Siparis yeniden yuklenince (teslim, tahsilat) kart talepleri
        // yeniden istemesin; yalniz durum degisince kurulur.
        key: ValueKey('sig-${o['id']}-${o['status']}'),
        order: o,
        onChanged: () => context.read<OrderDetailCubit>().load(silent: true),
        onResend: () => _approve(context, o),
        onShare: (doc) => showSharePdfSheet(context, o,
            title: doc.title,
            phrase: doc.phrase,
            fileName: doc.fileName,
            pdf: doc.bytes),
      );

  /// Durum degisikligi: once etkisini anlatan onay penceresi, sonra API.
  Future<void> _setStatus(
      BuildContext context, Map<String, dynamic> order, String s) async {
    if (_busy) return;
    final cubit = context.read<OrderDetailCubit>();
    final l = context.l10n;
    final ok = await _confirmStatus(context, order, s);
    if (!ok || !context.mounted) return;
    final err = await _withBusy(() => cubit.setStatus(s));
    if (!context.mounted) return;
    _snack(err ?? l.ordersDetailStatusUpdated(orderStatusLabel(l, s)));
    if (err == null &&
        (order['direction'] ?? '') == 'purchase' &&
        (s == 'confirmed' || s == 'delivered')) {
      await _offerCostUpdate(context, '${order['id']}');
    }
  }

  /// Alis onaylanip/teslim alininca: kart maliyetinden farkli alis fiyati varsa
  /// maliyet guncelleme paneli kendiliginden acilir. Fark yoksa sessiz kalir
  /// (detaydaki "Maliyetleri guncelle" dugmesi her zaman var). Oneri
  /// alinamazsa panel yine acilir ve hatayi "Tekrar dene" ile gosterir.
  Future<void> _offerCostUpdate(BuildContext context, String orderId) async {
    CostUpdatePlan? plan;
    try {
      plan = await CostUpdateRepository().plan(orderId);
      if (!plan.hasChanges) return;
    } catch (e) {
      debugPrint('maliyet onerisi alinamadi: $e');
      plan = null;
    }
    if (!context.mounted) return;
    await _openCostUpdate(context, orderId, plan: plan);
  }

  Future<void> _openCostUpdate(BuildContext context, String orderId,
      {CostUpdatePlan? plan}) async {
    final l = context.l10n;
    final n = await showCostUpdateSheet(context, orderId: orderId, plan: plan);
    if (n != null && context.mounted) _snack(l.ordersCostUpdateDone(n));
  }

  Widget _costUpdateButton(BuildContext context, Map<String, dynamic> o) =>
      OutlinedButton.icon(
        onPressed: _busy ? null : () => _openCostUpdate(context, '${o['id']}'),
        icon: const Icon(Icons.price_change_outlined, size: 18),
        label: Text(context.l10n.ordersCostUpdateAction),
      );

  Future<bool> _confirmStatus(
      BuildContext context, Map<String, dynamic> o, String to) {
    final p = context.palette;
    final l = context.l10n;
    final from = (o['status'] ?? '').toString();
    final purchase = (o['direction'] ?? '') == 'purchase';
    final total =
        money(o['grand_total'], currency: (o['currency'] ?? '').toString());
    final (String title, List<String> lines, String action, bool danger) =
        switch (to) {
      'confirmed' => (
          from == 'draft'
              ? l.ordersDetailConfirmDraftTitle
              : l.ordersDetailReconfirmTitle,
          [
            purchase
                ? l.ordersDetailConfirmLedgerPurchase(total)
                : l.ordersDetailConfirmLedgerSale(total),
            purchase
                ? l.ordersDetailConfirmPlanPurchase
                : l.ordersDetailConfirmPlanSale,
            l.ordersDetailConfirmLocked,
          ],
          l.ordersDetailConfirmAction,
          false,
        ),
      'delivered' => (
          l.ordersDetailDeliveredTitle,
          [
            l.ordersDetailDeliveredLine1,
            l.ordersDetailDeliveredLine2,
          ],
          l.ordersDetailDeliveredAction,
          false,
        ),
      'cancelled' => (
          from == 'draft'
              ? l.ordersDetailCancelDraftTitle
              : l.ordersDetailCancelOrderTitle,
          [
            if (from == 'draft')
              l.ordersDetailCancelDraftLine
            else ...[
              l.ordersDetailCancelLedgerLine(total),
              purchase
                  ? l.ordersDetailCancelAdvancePurchase
                  : l.ordersDetailCancelAdvanceSale,
              l.ordersDetailCancelDeliveries,
            ],
            if (!purchase) l.ordersDetailCancelCredit,
            l.ordersDetailCancelFinal,
          ],
          l.ordersDetailCancelAction,
          true,
        ),
      _ => (
          l.ordersDetailChangeStatusTitle,
          <String>[],
          l.ordersDetailChangeStatusAction,
          false
        ),
    };
    return confirmAction(
      context,
      title: title,
      confirmLabel: action,
      destructive: danger,
      content: SingleChildScrollView(
        child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (final line in lines)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Padding(
                          padding: const EdgeInsets.only(top: 6, right: 8),
                          child: Icon(Icons.circle,
                              size: 6, color: danger ? p.danger : p.primary),
                        ),
                        Expanded(
                            child: Text(line,
                                style:
                                    context.type.bodySm.copyWith(height: 1.4))),
                      ]),
                ),
            ]),
      ),
    );
  }

  Future<void> _deliver(
      BuildContext context, Map<String, dynamic> order) async {
    if (_busy) return;
    final l = context.l10n;
    final cubit = context.read<OrderDetailCubit>();
    final repo = widget.repository ?? OrderRepository();
    final items = [
      for (final b in orderLineBlocks(order))
        for (final it in b.items)
          {...it, if (b.isGroup) '_group_name': b.groupName},
    ];
    final purchase = (order['direction'] ?? '') == 'purchase';
    Map<String, String> warehouses = const {};
    final products = <String, Map<String, dynamic>>{};
    final categoryProducts = <String, List<Map<String, dynamic>>>{};
    List<Map<String, dynamic>> contacts = const [];
    String? loadErr;
    setState(() => _busy = true);
    try {
      // Teslimat diyalogu icin: urunlerin takip turu (seri/lot), kategori
      // kalemlerinde secilecek urunler ve teslim alan hekim listesi.
      final pids = {
        for (final it in items)
          if ((it['product_id'] ?? '').toString().isNotEmpty)
            '${it['product_id']}',
      };
      final cats = {
        for (final it in items)
          if ((it['category'] ?? '').toString().isNotEmpty &&
              (it['product_id'] ?? '').toString().isEmpty)
            '${it['category']}',
      };
      final r = await Future.wait([
        repo.warehouseNames(),
        Future.wait(pids.map((id) async {
          try {
            products[id] = await repo.product(id);
          } catch (_) {
            // Silinmis urun: takipsiz kabul edilir (teslimat engellenmez).
          }
        })),
        Future.wait(cats.map((c) =>
            repo.categoryProducts(c).then((ps) => categoryProducts[c] = ps))),
        if (!purchase) repo.contacts('${order['customer_id']}'),
      ]);
      warehouses = r[0] as Map<String, String>;
      if (!purchase) contacts = r[3] as List<Map<String, dynamic>>;
    } catch (e) {
      // Ag hatasi "depo yok" gibi gosterilmesin: diyalog acilmaz.
      loadErr = apiErrorMessage(e);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
    if (!context.mounted) return;
    if (loadErr != null) {
      return _snack(l.ordersDetailDeliveryLoadError(loadErr));
    }
    final result = await showDialog<DeliverResult>(
      context: context,
      // Girilen miktar/seri yanlislikla disari dokununca kaybolmasin.
      barrierDismissible: false,
      builder: (_) => DeliverDialog(
        items: items,
        warehouses: warehouses,
        products: products,
        categoryProducts: categoryProducts,
        contacts: contacts,
        purchase: purchase,
        loadLots: repo.stockLots,
        defaultWarehouseId: order['warehouse_id']?.toString(),
      ),
    );
    if (result == null || !context.mounted) return;
    // SKT'si gecmis parti secildiyse kullanici onayiyla tekrar gonderilir.
    String? err;
    try {
      final done = await runWithExpiredConfirm(context, (allow) async {
        await _withBusy(() => cubit.deliverOrThrow(result.lines,
            deliveredAt: result.deliveredAt,
            contactId: result.contactId,
            allowExpired: allow));
        return true;
      });
      if (done != true) return;
    } catch (e) {
      err = apiErrorMessage(e);
    }
    if (!context.mounted) return;
    _snack(err ??
        (purchase ? l.ordersDetailReceivedDone : l.ordersDetailDeliveredDone));
    if (err == null && purchase) {
      await _offerCostUpdate(context, '${order['id']}');
    }
  }

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<OrderDetailCubit, OrderDetailState>(
      builder: (context, state) {
        final l = context.l10n;
        final loaded = state.status == OrderDetailStatus.loaded;
        final purchase =
            loaded && (state.order['direction'] ?? '') == 'purchase';
        final actions = loaded
            ? [
                if (_editable(state.order))
                  IconButton(
                    tooltip: l.ordersDetailEditTooltip,
                    icon: const Icon(Icons.edit_outlined),
                    onPressed: _busy ? null : () => context.goEditOrder(id),
                  ),
                IconButton(
                  tooltip: l.ordersSendTooltip,
                  icon: const Icon(Icons.send_outlined),
                  onPressed: () async {
                    final view = await _documentView(context, state.order);
                    if (view != null && context.mounted) {
                      showShareOrderSheet(context, view);
                    }
                  },
                ),
                IconButton(
                  tooltip: l.ordersDetailPdfTooltip,
                  icon: const Icon(Icons.picture_as_pdf_outlined),
                  onPressed: () => _openSummary(context, state.order),
                ),
              ]
            : <Widget>[];
        final c = (state.order['code'] ?? '').toString();
        final title = c.isNotEmpty
            ? c
            : (purchase ? l.ordersPurchaseOrderTitle : l.ordersFallbackTitle);
        final wide = isWide(context);
        final body = switch (state.status) {
          OrderDetailStatus.loading =>
            const Center(child: CircularProgressIndicator()),
          OrderDetailStatus.error => Padding(
              padding: const EdgeInsets.all(24),
              child: HanioError(
                  message: state.error,
                  onRetry: () => context.read<OrderDetailCubit>().load()),
            ),
          OrderDetailStatus.loaded => Column(children: [
              // Aksiyon surerken ince ilerleme cubugu; sayfa spinner'a donmez.
              SizedBox(
                  height: 3,
                  child: _busy ? const LinearProgressIndicator() : null),
              Expanded(
                child: AbsorbPointer(
                  absorbing: _busy,
                  child: wide
                      ? _contentWide(context, state)
                      : _contentMobile(context, state),
                ),
              ),
            ]),
        };
        final code = (state.order['code'] ?? '').toString();
        return ShellTitle(
          title: loaded && code.isNotEmpty ? code : null,
          child: _frame(context, wide, title, actions, body),
        );
      },
    );
  }

  Widget _frame(BuildContext context, bool wide, String title,
      List<Widget> actions, Widget body) {
    final p = context.palette;
    if (wide) {
      return Column(children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
          decoration: BoxDecoration(
              color: p.surface,
              border: Border(bottom: BorderSide(color: p.line))),
          child: Row(children: [
            IconButton(
                tooltip: context.l10n.ordersDetailBackToList,
                icon: const Icon(Icons.arrow_back),
                onPressed: () => context.goOrders()),
            const SizedBox(width: 6),
            Text(title,
                style: Theme.of(context)
                    .textTheme
                    .titleLarge
                    ?.copyWith(color: p.onSurface)),
            const Spacer(),
            ...actions,
          ]),
        ),
        Expanded(child: body),
      ]);
    }
    return Scaffold(
      body: Column(
          children: [PageActionBar(actions: actions), Expanded(child: body)]),
    );
  }

  /// Yalniz taslak, odemesi ve teslimati baslamamis teklif duzenlenebilir
  /// (API PUT /orders/:id ile ayni kural).
  bool _editable(Map<String, dynamic> o) =>
      (o['status'] ?? '') == 'draft' &&
      ((o['paid_amount'] as num?) ?? 0) == 0 &&
      ((o['items'] as List?) ?? const [])
          .every((it) => ((it as Map)['delivered_quantity'] as num? ?? 0) == 0);

  Future<void> _openSummary(
      BuildContext context, Map<String, dynamic> order) async {
    final view = await _documentView(context, order);
    if (view == null || !context.mounted) return;
    Navigator.of(context, rootNavigator: true).push(MaterialPageRoute(
      builder: (_) => OrderSummaryPage(order: view),
    ));
  }

  /// Belge (PDF / paylasim) hangi opsiyonun olsun? Opsiyonlu taslakta secim
  /// sorulur ve opsiyon siparis bicimine cevrilir; diger durumlarda siparis.
  Future<Map<String, dynamic>?> _documentView(
      BuildContext context, Map<String, dynamic> order) async {
    final opts = orderOptions(order);
    if (opts.length < 2 || (order['status'] ?? '') != 'draft') return order;
    final l = context.l10n;
    final picked = await showDialog<Map<String, dynamic>>(
      context: context,
      builder: (ctx) => SimpleDialog(
        title: Text(l.ordersOptionsDocumentPick),
        children: [
          for (var i = 0; i < opts.length; i++)
            SimpleDialogOption(
              onPressed: () => Navigator.of(ctx).pop(opts[i]),
              child: ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 44),
                child: Row(children: [
                  Expanded(
                    child: Text(
                        optionDisplayLabel('${opts[i]['label'] ?? ''}', i),
                        style: ctx.type.body
                            .copyWith(fontWeight: FontWeight.w700)),
                  ),
                  Text(money(opts[i]['grand_total'],
                      currency: '${opts[i]['currency'] ?? 'TRY'}')),
                ]),
              ),
            ),
        ],
      ),
    );
    return picked == null ? null : optionAsOrder(order, picked);
  }

  // ------------------------------------------------------------------
  // MOBİL (dar) — tasarıma birebir
  // ------------------------------------------------------------------
  Widget _contentMobile(BuildContext context, OrderDetailState state) {
    final p = context.palette;
    final l = context.l10n;
    final o = state.order;
    final cur = (o['currency'] ?? '').toString();
    final fx = (o['fx_rate_to_try'] is num)
        ? (o['fx_rate_to_try'] as num).toDouble()
        : 1.0;
    final purchase = (o['direction'] ?? '') == 'purchase';
    final ps = (o['payment_status'] ?? '').toString();
    final st = (o['status'] ?? '').toString();
    final ds = (o['delivery_status'] ?? '').toString();
    final items = (o['items'] as List?) ?? const [];
    final insts = (o['installments'] as List?) ?? const [];
    final grand =
        (o['grand_total'] is num) ? (o['grand_total'] as num).toDouble() : 0.0;
    final name = state.customerName.isEmpty
        ? (purchase ? l.ordersDirectionPurchase : l.ordersDirectionSale)
        : state.customerName;
    final code = (o['code'] ?? '').toString();

    final children = <Widget>[];

    // Başlık kartı
    children.add(Container(
      decoration: BoxDecoration(
        color: p.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: p.line),
        boxShadow: p.shadowSm,
      ),
      padding: const EdgeInsets.all(18),
      child: Row(children: [
        Container(
          width: 48,
          height: 48,
          decoration: BoxDecoration(
              color: p.primaryTint, borderRadius: BorderRadius.circular(13)),
          child: Icon(
              purchase ? Icons.shopping_cart_outlined : Icons.sell_outlined,
              color: p.primaryInk,
              size: 22),
        ),
        const SizedBox(width: 14),
        Expanded(
          child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: context.type.subtitle),
                if (code.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 2),
                    child: Text(code,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: context.type.caption),
                  ),
                if (state.contact != null) _contactLine(p, state.contact!),
              ]),
        ),
        const SizedBox(width: 10),
        _statusChip(p, orderStatusLabel(l, st), st),
      ]),
    ));
    children.add(const SizedBox(height: 12));

    // Etiket satırı (alış/satış · ödeme · teslim)
    children.add(Wrap(spacing: 6, runSpacing: 6, children: [
      _chip(p, purchase ? l.ordersDirectionPurchase : l.ordersDirectionSale,
          bg: p.primaryTint, fg: p.primaryInk),
      if (orderOwesPayment(st)) _paymentChip(p, orderPaymentLabel(l, ps), ps),
      _chip(p, l.ordersDeliveryChip(orderDeliveryLabel(l, ds)),
          bg: p.surfaceAlt, fg: p.ink2),
    ]));
    children.add(const SizedBox(height: 12));

    // Tutar KPI (3'lü). IntrinsicHeight: ListView içinde sınırsız yükseklik
    // olduğundan, stretch'in sonsuz yüksekliğe gitmemesi için gerekli.
    children.add(IntrinsicHeight(
      child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        // Taslak teklif ve iptal siparis borc degildir: odenen/kalan yerine tutar.
        if (!orderOwesPayment(st)) ...[
          _kpi(
              p,
              st == 'draft' ? l.ordersOfferAmount : l.ordersAmount,
              money(o['grand_total'], currency: cur),
              st == 'draft' ? p.onSurface : p.ink3),
          const SizedBox(width: 8),
          _kpi(p, l.ordersPayment, _noPaymentKpi(st), p.ink3),
        ] else ...[
          _kpi(p, l.ordersGrandTotal, money(o['grand_total'], currency: cur),
              p.onSurface),
          const SizedBox(width: 8),
          _kpi(p, l.ordersPaid, money(o['paid_amount'], currency: cur),
              p.primaryInk),
          const SizedBox(width: 8),
          _kpi(p, l.ordersRemaining,
              money(o['remaining_amount'], currency: cur), p.accentInk),
        ],
      ]),
    ));
    children.add(const SizedBox(height: 12));
    if (_returned(o) > 0) {
      children.add(_returnedNote(p, o, cur));
      children.add(const SizedBox(height: 12));
    }
    final optionsCard = _optionsCard(p, o);
    if (optionsCard != null) {
      children.add(optionsCard);
      children.add(const SizedBox(height: 12));
    }

    // Taslak: onay + bilgi kutusu
    if (st == 'draft') {
      children.add(SizedBox(
        width: double.infinity,
        child: FilledButton.icon(
          onPressed: () => _approve(context, o),
          icon: const Icon(Icons.done_all, size: 18),
          label: Text(l.ordersDetailApprove,
              style: const TextStyle(fontWeight: FontWeight.w800)),
        ),
      ));
      children.add(const SizedBox(height: 8));
      if (!purchase) {
        children.add(_signatureCard(context, o));
        children.add(const SizedBox(height: 8));
      }
      children
          .add(_cancelButton(context, o, label: l.ordersDetailCancelAction));
      children.add(const SizedBox(height: 10));
      children.add(Container(
        decoration: BoxDecoration(
          color: p.surfaceAlt,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: p.line2),
        ),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Icon(Icons.info_outline, size: 16, color: p.ink2),
          const SizedBox(width: 10),
          Expanded(
              child: Text(
                  purchase
                      ? l.ordersDetailDraftInfoPurchase
                      : l.ordersDetailDraftInfoSale,
                  style: context.type.label
                      .copyWith(fontWeight: FontWeight.w400, height: 1.35))),
        ]),
      ));
      children.add(const SizedBox(height: 12));
    }

    for (final w in _quoteCleanup(context, state)) {
      children.addAll([w, const SizedBox(height: 12)]);
    }

    // Durum cipleri yok: durum yalniz aksiyonlarla degisir (onay/iptal
    // dugmeleri; "Teslim" tum kalemler teslim edilince kendiliginden).

    // Ürün Teslimatı
    children.add(_sectionTitle(p, l.ordersDetailDeliverySection));
    children.add(const SizedBox(height: 8));
    children.add(_softCard(
      p,
      child: Column(children: [
        ..._groupedLines(p, o, cur,
            (it, last) => _deliveryLine(context, p, it, cur, last: last)),
        const SizedBox(height: 12),
        ..._subtotalRows(p, o, cur),
        _totRow(p, l.ordersVat, o['tax_total'], cur),
        _totRow(p, l.ordersGrandTotal, o['grand_total'], cur, bold: true),
        if (cur != 'TRY' && fx > 0)
          _totRow(p, l.ordersTryEquivalent(qty(fx)), grand * fx, 'TRY',
              muted: true),
        const SizedBox(height: 4),
      ]),
    ));

    // Teslim et / al
    // Teslimat yalniz onayli sipariste (taslak/iptal: API de reddeder).
    if (ds != 'delivered' &&
        items.isNotEmpty &&
        st != 'draft' &&
        st != 'cancelled') {
      children.add(const SizedBox(height: 12));
      children.add(SizedBox(
        width: double.infinity,
        child: FilledButton.icon(
          onPressed: () => _deliver(context, o),
          icon: Icon(
              purchase ? Icons.call_received : Icons.local_shipping_outlined,
              size: 18),
          label: Text(
              purchase
                  ? l.ordersDetailReceiveButton
                  : l.ordersDetailDeliverButton,
              style: const TextStyle(fontWeight: FontWeight.w800)),
        ),
      ));
    }

    // Teslim edilmis kalem varsa iade (stok, cari ve siparis borcu otomatik).
    if (orderCanReturn(o)) {
      children.add(const SizedBox(height: 8));
      children.add(SizedBox(
        width: double.infinity,
        child: OutlinedButton.icon(
          onPressed: () => context.goNewReturn(
              customerId: '${o['customer_id']}',
              orderId: '${o['id']}',
              direction: purchase ? 'purchase' : 'sale'),
          icon: const Icon(Icons.assignment_return_outlined, size: 18),
          label: Text(
              purchase
                  ? l.ordersDetailReturnToSupplier
                  : l.ordersDetailTakeReturn,
              style: const TextStyle(fontWeight: FontWeight.w800)),
        ),
      ));
    }

    // Onayli/teslim alinmis alis: urun karti maliyetlerini faturadan guncelle.
    if (offersCostUpdate(o)) {
      children.add(const SizedBox(height: 8));
      children.add(SizedBox(
          width: double.infinity, child: _costUpdateButton(context, o)));
    }

    // Onayli siparis: iptal (durum cipleri kalktigi icin tek yol). Iadesi
    // olan siparis iptal edilemez (API reddeder).
    // Imzali belgeler satis bittikten sonra da (teslim edildi, iptal)
    // gorunur; eskiden kart yalniz taslak/onayli sipariste ciziliyordu.
    if (st != 'draft' && !purchase) {
      children.add(const SizedBox(height: 8));
      children.add(_signatureCard(context, o));
    }
    if (st == 'confirmed') {
      if (!orderHasReturns(o)) {
        children.add(const SizedBox(height: 8));
        children
            .add(_cancelButton(context, o, label: l.ordersDetailCancelOrder));
      }
    }

    // Ödeme Planı
    if (insts.isNotEmpty) {
      children.add(const SizedBox(height: 14));
      children.add(_sectionTitle(
          p,
          switch (st) {
            'draft' => l.ordersDetailPlanDraft,
            'cancelled' => l.ordersDetailPlanCancelled,
            _ => l.ordersDetailPlan
          }));
      children.add(const SizedBox(height: 8));
      children.add(_softCard(
        p,
        child: Column(children: [
          for (int i = 0; i < insts.length; i++)
            _instLine(p, Map<String, dynamic>.from(insts[i] as Map), cur,
                last: i == insts.length - 1, inactive: _instInactiveLabel(st)),
        ]),
      ));
    }
    final pay = _collectButton(context, o);
    if (pay != null) {
      children.add(const SizedBox(height: 8));
      children.add(SizedBox(width: double.infinity, child: pay));
    }

    // Not
    final notes = (o['notes'] ?? '').toString();
    if (notes.isNotEmpty) {
      children.add(const SizedBox(height: 14));
      children.add(_sectionTitle(p, l.ordersDetailNote));
      children.add(const SizedBox(height: 8));
      children.add(_softCard(
        p,
        pad: const EdgeInsets.all(16),
        child: Text(notes,
            style:
                context.type.bodySm.copyWith(height: 1.5, color: p.onSurface)),
      ));
    }

    return RefreshIndicator(
      onRefresh: () async {
        final err = await context.read<OrderDetailCubit>().load(silent: true);
        if (err != null && mounted) _snack(err);
      },
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 116),
        children: children,
      ),
    );
  }

  /// Kategori hakki kalemi (urunsuz; urun teslimatta secilir).
  static bool _isCategory(Map it) =>
      (it['category'] ?? '').toString().isNotEmpty &&
      (it['product_id'] ?? '').toString().isEmpty;

  Widget _deliveryLine(
      BuildContext context, AppPalette p, Map<String, dynamic> it, String cur,
      {required bool last}) {
    final q =
        (it['quantity'] is num) ? (it['quantity'] as num).toDouble() : 0.0;
    final dq = (it['delivered_quantity'] is num)
        ? (it['delivered_quantity'] as num).toDouble()
        : 0.0;
    final l = context.l10n;
    final ratio = q > 0 ? (dq / q).clamp(0.0, 1.0) : 0.0;
    final full = q > 0 && dq >= q;
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 14),
      decoration: BoxDecoration(
        border: last ? null : Border(bottom: BorderSide(color: p.line)),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Expanded(
            child:
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                if (_isCategory(it)) ...[
                  const CategoryBadge(),
                  const SizedBox(width: 6)
                ],
                Flexible(
                  child: Text(
                      (it['name_snapshot'] ?? l.ordersProductFallback)
                          .toString(),
                      style: context.type.body
                          .copyWith(fontWeight: FontWeight.w800)),
                ),
              ]),
              const SizedBox(height: 2),
              Text(
                  l.ordersDetailLineDelivered(
                      qty(it['delivered_quantity'] ?? 0),
                      qty(it['quantity']),
                      money(lineAmount(it), currency: cur)),
                  style: context.type.caption),
            ]),
          ),
          if (full)
            _iconChip(p, Icons.check, l.ordersDetailLineDone,
                bg: p.primaryTint, fg: p.primaryInk),
        ]),
        const SizedBox(height: 9),
        ClipRRect(
          borderRadius: BorderRadius.circular(999),
          child: Container(
            height: 6,
            color: p.surfaceAlt,
            child: FractionallySizedBox(
              alignment: Alignment.centerLeft,
              widthFactor: ratio,
              child: Container(color: full ? p.primary : p.primaryVariant),
            ),
          ),
        ),
      ]),
    );
  }

  // ------------------------------------------------------------------
  // Kalem listesi: paket bilesenleri paket basligi altinda, girintili
  // ------------------------------------------------------------------

  /// [row] her kalem icin cagrilir; ikinci arguman listenin son satiri mi.
  List<Widget> _groupedLines(
    AppPalette p,
    Map<String, dynamic> o,
    String cur,
    Widget Function(Map<String, dynamic> it, bool last) row,
  ) {
    final blocks = orderLineBlocks(o);
    final out = <Widget>[];
    for (var bi = 0; bi < blocks.length; bi++) {
      final b = blocks[bi];
      final lastBlock = bi == blocks.length - 1;
      if (!b.isGroup) {
        out.add(row(b.items.first, lastBlock));
        continue;
      }
      out.add(_groupHeader(p, b, cur));
      out.add(Container(
        margin: const EdgeInsets.only(left: 7),
        padding: const EdgeInsets.only(left: 12),
        decoration: BoxDecoration(
            border: Border(left: BorderSide(color: p.accentBg, width: 2))),
        child: Column(children: [
          for (var j = 0; j < b.items.length; j++)
            row(b.items[j], lastBlock && j == b.items.length - 1),
        ]),
      ));
    }
    return out;
  }

  /// Paket basligi (ayrac): ad (+ adet) solda, paketin KDV haric toplami
  /// sagda (tutar sutunuyla hizali), altinda cizgi.
  Widget _groupHeader(AppPalette p, OrderLineBlock b, String cur) => Container(
        margin: const EdgeInsets.only(top: 12, bottom: 2),
        padding: const EdgeInsets.only(bottom: 6),
        decoration: BoxDecoration(
            border: Border(
                bottom: BorderSide(color: p.accentInk.withValues(alpha: .45)))),
        child: Row(children: [
          Icon(Icons.inventory_2_outlined, size: 16, color: p.accentInk),
          const SizedBox(width: 7),
          Expanded(
            child: Text(
              b.groupQty == 1
                  ? b.groupName
                  : '${b.groupName}  ×${qty(b.groupQty)}',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: context.type.bodySm
                  .copyWith(fontWeight: FontWeight.w800, color: p.onSurface),
            ),
          ),
          const SizedBox(width: 8),
          Text(money(b.groupTotal, currency: cur), style: context.type.label),
        ]),
      );

  Widget _wideItemRow(AppPalette p, Map<String, dynamic> it, String cur) {
    final l = context.l10n;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 7),
      child: Row(children: [
        Expanded(
            child:
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            if (_isCategory(it)) ...[
              const CategoryBadge(),
              const SizedBox(width: 6)
            ],
            Flexible(
              child: Text(
                  (it['name_snapshot'] ?? l.ordersProductFallback).toString(),
                  style: TextStyle(
                      fontWeight: FontWeight.w700, color: p.onSurface)),
            ),
          ]),
          Text(
            l.ordersDetailItemQty(qty(it['quantity']),
                    money(it['unit_price'], currency: cur)) +
                ((it['discount'] ?? 0) != 0
                    ? l.ordersDetailItemDiscount(
                        money(it['discount'], currency: cur))
                    : '') +
                ((it['discount'] ?? 0) != 0 && it['discount_qty'] != null
                    ? l.ordersDetailItemDiscountQty(qty(it['discount_qty']))
                    : '') +
                ((it['tax_rate'] ?? 0) != 0
                    ? l.ordersDetailItemVat(qty(it['tax_rate']))
                    : ''),
            style: context.type.caption,
          ),
          if ((it['delivered_quantity'] ?? 0) != 0)
            Text(
                l.ordersDetailItemDelivered(
                    qty(it['delivered_quantity']), qty(it['quantity'])),
                style: context.type.caption.copyWith(color: p.primaryInk)),
        ])),
        Text(money(lineAmount(it), currency: cur),
            style: TextStyle(fontWeight: FontWeight.w700, color: p.onSurface)),
      ]),
    );
  }

  /// [draft]: taslak teklifin plani — borc degildir, "Taslak" olarak gosterilir.
  double _returned(Map<String, dynamic> o) =>
      (o['returned_amount'] as num?)?.toDouble() ?? 0;

  /// Iade ile siparisin borcundan dusulen tutar (Kalan bunu zaten dusmus gelir).
  Widget _returnedNote(AppPalette p, Map<String, dynamic> o, String cur) =>
      Row(children: [
        Icon(Icons.assignment_return_outlined, size: 16, color: p.ink3),
        const SizedBox(width: 6),
        Expanded(
          child: Text(
              context.l10n
                  .ordersDetailReturnedNote(money(_returned(o), currency: cur)),
              style: context.type.label),
        ),
      ]);

  /// Borc dogurmayan sipariste KPI'daki odeme notu.
  String _noPaymentKpi(String st) => st == 'draft'
      ? context.l10n.ordersDetailNoPaymentDraft
      : context.l10n.ordersDetailNoPaymentCancelled;

  /// Borc dogurmayan sipariste taksit satirinin etiketi (null = gercek taksit durumu).
  String? _instInactiveLabel(String st) => switch (st) {
        'draft' => context.l10n.ordersStatusDraft,
        'cancelled' => context.l10n.ordersStatusCancelled,
        _ => null
      };

  Widget _instLine(AppPalette p, Map<String, dynamic> t, String cur,
      {required bool last, String? inactive}) {
    final l = context.l10n;
    final status = (t['status'] ?? '').toString();
    final paid = status == 'paid';
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 13),
      decoration: BoxDecoration(
        border: last ? null : Border(bottom: BorderSide(color: p.line)),
      ),
      child: Row(children: [
        Container(
          width: 28,
          height: 28,
          alignment: Alignment.center,
          decoration: BoxDecoration(
              color: p.surfaceAlt, borderRadius: BorderRadius.circular(9)),
          child: Text('${t['seq'] ?? ''}',
              style: context.type.label.copyWith(fontWeight: FontWeight.w800)),
        ),
        const SizedBox(width: 12),
        Expanded(
          child:
              Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(money(t['amount'], currency: cur),
                style: context.type.bodySm
                    .copyWith(fontWeight: FontWeight.w700, color: p.onSurface)),
            Text(l.ordersDetailDue(dayText(t['due_date'])),
                style: context.type.caption),
          ]),
        ),
        if (inactive != null)
          _chip(p, inactive, bg: p.surfaceAlt, fg: p.ink3)
        else if (paid)
          _iconChip(p, Icons.check_circle_outline, l.ordersInstPaid,
              bg: p.primaryTint, fg: p.primaryInk)
        else
          _chip(p, installmentStatusLabel(l, status),
              bg: p.surfaceAlt, fg: p.ink2),
      ]),
    );
  }

  // ------------------------------------------------------------------
  // WEB (geniş) — mevcut düzen, palette'e çevrildi
  // ------------------------------------------------------------------
  Widget _contentWide(BuildContext context, OrderDetailState state) {
    final p = context.palette;
    final l = context.l10n;
    final o = state.order;
    final cur = (o['currency'] ?? '').toString();
    final fx = (o['fx_rate_to_try'] is num)
        ? (o['fx_rate_to_try'] as num).toDouble()
        : 1.0;
    final purchase = (o['direction'] ?? '') == 'purchase';
    final ps = (o['payment_status'] ?? '').toString();
    final ds = (o['delivery_status'] ?? '').toString();
    final st = (o['status'] ?? '').toString();
    final items = (o['items'] as List?) ?? const [];
    final insts = (o['installments'] as List?) ?? const [];
    final grand =
        (o['grand_total'] is num) ? (o['grand_total'] as num).toDouble() : 0.0;

    final head = Row(children: [
      Container(
        width: 52,
        height: 52,
        decoration: BoxDecoration(
            color: p.primaryTint, borderRadius: BorderRadius.circular(15)),
        child: Icon(
            purchase ? Icons.shopping_cart_outlined : Icons.sell_outlined,
            color: p.primaryInk,
            size: 24),
      ),
      const SizedBox(width: 14),
      Expanded(
          child:
              Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(
            state.customerName.isEmpty
                ? (purchase ? l.ordersDirectionPurchase : l.ordersDirectionSale)
                : state.customerName,
            style: Theme.of(context)
                .textTheme
                .titleLarge
                ?.copyWith(color: p.onSurface)),
        if ((o['code'] ?? '').toString().isNotEmpty)
          Text(o['code'].toString(), style: TextStyle(color: p.ink3)),
        if (state.contact != null) _contactLine(p, state.contact!),
        const SizedBox(height: 6),
        Wrap(spacing: 6, runSpacing: 4, children: [
          _chip(p, purchase ? l.ordersDirectionPurchase : l.ordersDirectionSale,
              bg: p.primaryTint, fg: p.primaryInk),
          _statusChip(p, orderStatusLabel(l, st), st),
          if (orderOwesPayment(st))
            _paymentChip(p, orderPaymentLabel(l, ps), ps),
          _chip(p, l.ordersDeliveryChip(orderDeliveryLabel(l, ds)),
              bg: p.surfaceAlt, fg: p.ink2),
        ]),
      ])),
    ]);

    final kpi = Row(children: [
      if (!orderOwesPayment(st)) ...[
        _kpi(
            p,
            st == 'draft' ? l.ordersOfferAmount : l.ordersAmount,
            money(o['grand_total'], currency: cur),
            st == 'draft' ? p.onSurface : p.ink3),
        const SizedBox(width: 10),
        _kpi(p, l.ordersPayment, _noPaymentKpi(st), p.ink3),
      ] else ...[
        _kpi(p, l.ordersGrandTotal, money(o['grand_total'], currency: cur),
            p.onSurface),
        const SizedBox(width: 10),
        _kpi(p, l.ordersPaid, money(o['paid_amount'], currency: cur),
            p.primaryInk),
        const SizedBox(width: 10),
        _kpi(p, l.ordersRemaining, money(o['remaining_amount'], currency: cur),
            p.accentInk),
      ],
    ]);

    final itemsCard = _card(p,
        title: l.ordersDetailItemsTitle(items.length),
        child: Column(children: [
          ..._groupedLines(p, o, cur, (it, _) => _wideItemRow(p, it, cur)),
          Divider(height: 20, color: p.line),
          ..._subtotalRows(p, o, cur),
          _totRow(p, l.ordersVat, o['tax_total'], cur),
          _totRow(p, l.ordersGrandTotal, o['grand_total'], cur, bold: true),
          if (cur != 'TRY' && fx > 0)
            _totRow(p, l.ordersTryEquivalent(qty(fx)), grand * fx, 'TRY',
                muted: true),
        ]));

    final instCard = insts.isEmpty
        ? null
        : _card(p,
            title: switch (st) {
              'draft' => l.ordersDetailScheduleDraft,
              'cancelled' => l.ordersDetailScheduleCancelled,
              _ => l.ordersDetailSchedule(insts.length)
            },
            child: Column(children: [
              for (int i = 0; i < insts.length; i++)
                _instLine(p, Map<String, dynamic>.from(insts[i] as Map), cur,
                    last: i == insts.length - 1,
                    inactive: _instInactiveLabel(st)),
            ]));

    final notesCard = (o['notes'] ?? '').toString().isEmpty
        ? null
        : _card(p,
            title: l.ordersDetailNote,
            child: Text(o['notes'].toString(),
                style: TextStyle(height: 1.5, color: p.onSurface)));

    final side = _card(p,
        title: l.ordersDetailActions,
        child:
            Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text(l.ordersDetailDate(dayText(o['order_date'])),
              style: context.type.caption),
          const SizedBox(height: 12),
          if (ds != 'delivered' &&
              items.isNotEmpty &&
              st != 'draft' &&
              st != 'cancelled')
            FilledButton.tonalIcon(
              onPressed: () => _deliver(context, o),
              icon: Icon(purchase
                  ? Icons.call_received
                  : Icons.local_shipping_outlined),
              label: Text(purchase
                  ? l.ordersDetailReceiveButton
                  : l.ordersDetailDeliverButton),
            ),
          if (_collectButton(context, o) case final pay?) ...[
            const SizedBox(height: 8),
            pay,
          ],
          if (orderCanReturn(o)) ...[
            const SizedBox(height: 8),
            OutlinedButton.icon(
              onPressed: () => context.goNewReturn(
                  customerId: '${o['customer_id']}',
                  orderId: '${o['id']}',
                  direction: purchase ? 'purchase' : 'sale'),
              icon: const Icon(Icons.assignment_return_outlined, size: 18),
              label: Text(purchase
                  ? l.ordersDetailReturnToSupplier
                  : l.ordersDetailTakeReturn),
            ),
          ],
          if (offersCostUpdate(o)) ...[
            const SizedBox(height: 8),
            _costUpdateButton(context, o),
          ],
          if (st == 'draft') ...[
            FilledButton.icon(
              onPressed: () => _approve(context, o),
              icon: const Icon(Icons.done_all, size: 18),
              label: Text(l.ordersDetailApprove),
            ),
            const SizedBox(height: 8),
            if (!purchase) ...[
              _signatureCard(context, o),
              const SizedBox(height: 8)
            ],
            _cancelButton(context, o, label: l.ordersDetailCancelAction),
          ] else ...[
            // Onayli, teslim edilmis ya da iptal: imzali belgeler hep erisilir.
            if (!purchase) ...[
              const SizedBox(height: 8),
              _signatureCard(context, o)
            ],
            if (st == 'confirmed' && !orderHasReturns(o)) ...[
              const SizedBox(height: 8),
              _cancelButton(context, o, label: l.ordersDetailCancelOrder),
            ],
          ],
          for (final w in _quoteCleanup(context, state)) ...[
            const SizedBox(height: 12),
            w,
          ],
        ]));

    final optionsCard = _optionsCard(p, o);
    final mainCol = <Widget>[
      if (optionsCard != null) ...[optionsCard, const SizedBox(height: 16)],
      itemsCard,
    ];
    if (instCard != null) {
      mainCol.addAll([const SizedBox(height: 16), instCard]);
    }
    if (notesCard != null) {
      mainCol.addAll([const SizedBox(height: 16), notesCard]);
    }

    return ListView(
      padding: const EdgeInsets.fromLTRB(24, 16, 24, 116),
      children: [
        Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 1000),
            child: Column(children: [
              head,
              const SizedBox(height: 16),
              kpi,
              if (_returned(o) > 0) ...[
                const SizedBox(height: 10),
                _returnedNote(p, o, cur)
              ],
              const SizedBox(height: 16),
              Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Expanded(child: Column(children: mainCol)),
                const SizedBox(width: 16),
                SizedBox(width: 300, child: side),
              ]),
            ]),
          ),
        ),
      ],
    );
  }

  // ------------------------------------------------------------------
  // Ortak parçalar
  // ------------------------------------------------------------------
  /// Opsiyonlu teklif: taslakta opsiyon kartlari; onayda secilen bandi ve
  /// salt okunur "Secilmeyen opsiyonlar". Opsiyonsuz teklifte null.
  Widget? _optionsCard(AppPalette p, Map<String, dynamic> o) {
    final l = context.l10n;
    final opts = orderOptions(o);
    if (opts.length < 2) return null;
    final sel = selectedOption(o);
    if (sel != null) {
      final declined = declinedOptions(o);
      final idx = opts.indexOf(sel);
      return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
              color: p.primaryTint, borderRadius: BorderRadius.circular(12)),
          child: Row(children: [
            Icon(Icons.check_circle_outline, size: 20, color: p.primaryInk),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                  l.ordersOptionsSelected(
                      optionDisplayLabel('${sel['label'] ?? ''}', idx)),
                  style: context.type.body.copyWith(
                      fontWeight: FontWeight.w800, color: p.primaryInk)),
            ),
          ]),
        ),
        if (declined.isNotEmpty) ...[
          const SizedBox(height: 10),
          _softCard(p,
              pad: EdgeInsets.zero,
              child: Material(
                type: MaterialType.transparency,
                child: ExpansionTile(
                  shape: const Border(),
                  collapsedShape: const Border(),
                  title: Text(l.ordersOptionsDeclined(declined.length),
                      style: context.type.bodySm
                          .copyWith(fontWeight: FontWeight.w800)),
                  childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                  children: [
                    for (final d in declined)
                      _optionRow(p, d, opts.indexOf(d), muted: true),
                  ],
                ),
              )),
        ],
      ]);
    }
    if ((o['status'] ?? '') != 'draft') return null;
    return _card(p,
        title: '${l.ordersOptionsTitle} (${opts.length})',
        child:
            Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          for (var i = 0; i < opts.length; i++) _optionRow(p, opts[i], i),
          const SizedBox(height: 4),
          Text(l.ordersOptionsListLowest, style: context.type.caption),
        ]));
  }

  Widget _optionRow(AppPalette p, Map<String, dynamic> opt, int i,
      {bool muted = false}) {
    final l = context.l10n;
    final n = optionInstallmentCount(opt);
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: muted ? p.surfaceAlt : p.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
            color:
                opt['is_recommended'] == true && !muted ? p.primary : p.line),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          Expanded(
            child: Text(optionDisplayLabel('${opt['label'] ?? ''}', i),
                style: context.type.body.copyWith(fontWeight: FontWeight.w800)),
          ),
          if (opt['is_recommended'] == true) ...[
            _chip(p, l.ordersOptionsRecommended,
                bg: p.accentBg, fg: p.accentInk),
            const SizedBox(width: 8),
          ],
          Text(
              money(opt['grand_total'],
                  currency: '${opt['currency'] ?? 'TRY'}'),
              style: context.type.body.copyWith(fontWeight: FontWeight.w800)),
        ]),
        const SizedBox(height: 4),
        Text(
            '${l.ordersOptionsItems(optionItemCount(opt))} · '
            '${n > 1 ? l.ordersOptionsInstallments(n) : l.ordersOptionsSinglePay}',
            style: context.type.caption),
      ]),
    );
  }

  Widget _sectionTitle(AppPalette p, String t) => Padding(
        padding: const EdgeInsets.only(left: 2),
        child: Text(t, style: context.type.title),
      );

  Widget _softCard(AppPalette p,
          {required Widget child,
          EdgeInsets pad = const EdgeInsets.symmetric(horizontal: 16)}) =>
      Container(
        width: double.infinity,
        padding: pad,
        decoration: BoxDecoration(
          color: p.surface,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: p.line),
          boxShadow: p.shadowSm,
        ),
        child: child,
      );

  Widget _card(AppPalette p, {required String title, required Widget child}) =>
      Container(
        width: double.infinity,
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: p.surface,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: p.line),
          boxShadow: p.shadowSm,
        ),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(title,
              style: context.type.bodySm
                  .copyWith(fontWeight: FontWeight.w800, color: p.onSurface)),
          const SizedBox(height: 10),
          child,
        ]),
      );

  Widget _kpi(AppPalette p, String l, String v, Color c) => Expanded(
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 12),
          decoration: BoxDecoration(
            color: p.surface,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: p.line),
            boxShadow: p.shadowSm,
          ),
          child:
              Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(l, style: context.type.micro),
            const SizedBox(height: 2),
            FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text(v,
                    style: context.type.button
                        .copyWith(color: c, letterSpacing: -.3))),
          ]),
        ),
      );

  /// Ara toplam satirlari: genel (fatura alti) iskonto varsa iskonto oncesi
  /// ara toplam, "Genel iskonto" ve "KDV matrahi" (API subtotal'i net tutar).
  List<Widget> _subtotalRows(AppPalette p, Map<String, dynamic> o, String cur) {
    final l = context.l10n;
    final st = orderSubtotals(o);
    final kind = generalDiffKind(st.discount);
    return [
      _totRow(p, l.ordersSubtotal, st.gross, cur),
      if (kind != GeneralDiffKind.none) ...[
        // Alista negatif fark "Fatura farki" olarak eklenir.
        _totRow(
            p,
            kind == GeneralDiffKind.surcharge
                ? l.ordersInvoiceDifference
                : l.ordersGeneralDiscount,
            -st.discount,
            cur),
        _totRow(p, l.ordersVatBase, st.net, cur),
      ],
    ];
  }

  Widget _totRow(AppPalette p, String label, dynamic value, String cur,
          {bool bold = false, bool muted = false}) =>
      Padding(
        padding: const EdgeInsets.symmetric(vertical: 3),
        child:
            Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
          Text(label,
              style: (muted ? context.type.caption : context.type.bodySm)
                  .copyWith(color: bold ? p.onSurface : p.ink2)),
          Text(money(value, currency: cur),
              style: (muted ? context.type.caption : context.type.bodySm)
                  .copyWith(
                      fontWeight: bold ? FontWeight.w800 : FontWeight.w600,
                      color: p.onSurface)),
        ]),
      );

  Widget _chip(AppPalette p, String t,
          {required Color bg, required Color fg}) =>
      Container(
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
        decoration:
            BoxDecoration(color: bg, borderRadius: BorderRadius.circular(999)),
        child: Text(t,
            style: context.type.caption
                .copyWith(fontWeight: FontWeight.w800, color: fg)),
      );

  Widget _iconChip(AppPalette p, IconData icon, String t,
          {required Color bg, required Color fg}) =>
      Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration:
            BoxDecoration(color: bg, borderRadius: BorderRadius.circular(999)),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Icon(icon, size: 13, color: fg),
          const SizedBox(width: 5),
          Text(t,
              style: context.type.caption
                  .copyWith(fontWeight: FontWeight.w800, color: fg)),
        ]),
      );

  Widget _statusChip(AppPalette p, String label, String st) {
    Color bg, fg;
    switch (st) {
      case 'confirmed':
      case 'delivered':
        bg = p.primaryTint;
        fg = p.primaryInk;
        break;
      case 'cancelled':
        bg = p.dangerBg;
        fg = p.danger;
        break;
      default:
        bg = p.surfaceAlt;
        fg = p.ink2;
    }
    return _chip(p, label, bg: bg, fg: fg);
  }

  Widget _paymentChip(AppPalette p, String label, String ps) {
    Color bg, fg;
    switch (ps) {
      case 'paid':
        bg = p.primaryTint;
        fg = p.primaryInk;
        break;
      case 'partial':
        bg = p.accentBg;
        fg = p.accentInk;
        break;
      case 'unpaid':
        bg = p.dangerBg;
        fg = p.danger;
        break;
      default:
        bg = p.surfaceAlt;
        fg = p.ink2;
    }
    return _chip(p, label, bg: bg, fg: fg);
  }

  /// Siparise bagli yetkili kisi (baglanti): ad · unvan, altinda telefon / e-posta.
  Widget _contactLine(AppPalette p, Map<String, dynamic> c) {
    String s(String k) => (c[k] ?? '').toString().trim();
    final head = [s('name'), if (s('title').isNotEmpty) s('title')].join(' · ');
    final reach = [
      if (s('phone').isNotEmpty) s('phone'),
      if (s('email').isNotEmpty) s('email')
    ].join('  ·  ');
    return Padding(
      padding: const EdgeInsets.only(top: 5),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Padding(
          padding: const EdgeInsets.only(top: 1),
          child: Icon(Icons.person_outline, size: 15, color: p.primary),
        ),
        const SizedBox(width: 5),
        Expanded(
          child:
              Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(context.l10n.ordersDetailContact(head),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: context.type.label),
            if (reach.isNotEmpty)
              Text(reach,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: context.type.caption),
          ]),
        ),
      ]),
    );
  }

  /// "Diger acik teklifleri iptal et": musterinin diger taslak teklifleri
  /// secilerek toplu iptal edilir (API hak iadesi + imza talebi kapatma).
  Future<void> _cancelOtherQuotes(
      BuildContext context, OrderDetailState state) async {
    if (_busy) return;
    final l = context.l10n;
    final cubit = context.read<OrderDetailCubit>();
    final ids = await showQuoteSelectDialog(context,
        title: l.ordersQuotesCancelTitle,
        intro: l.ordersQuotesCancelIntro,
        confirmLabel: l.ordersQuotesCancelConfirm,
        quotes: state.otherQuotes);
    if (ids == null || !context.mounted) return;
    if (ids.isEmpty) return _snack(l.ordersQuotesNoneSelected);
    final err = await _withBusy(() => cubit.cancelQuotes(ids));
    if (!context.mounted) return;
    _snack(err ?? l.ordersQuotesCancelledCount(ids.length));
  }

  /// Iptal edilmis teklifi kalici siler; basarida listeye doner.
  Future<void> _deleteQuote(BuildContext context) async {
    if (_busy) return;
    final l = context.l10n;
    final cubit = context.read<OrderDetailCubit>();
    final ok = await confirmAction(context,
        title: l.ordersQuotesDeleteTitle,
        message: l.ordersQuotesDeleteMessage,
        confirmLabel: l.ordersQuotesDelete);
    if (!ok || !context.mounted) return;
    final err = await _withBusy(cubit.deleteQuote);
    if (!context.mounted) return;
    _snack(err ?? l.ordersQuotesDeleted);
    if (err == null) context.goOrders();
  }

  /// Teklif temizligi bolumu: diger acik teklifler onerisi ve iptal edilmis
  /// teklifi silme. Gosterilecek bir sey yoksa bos liste.
  List<Widget> _quoteCleanup(BuildContext context, OrderDetailState state) {
    final p = context.palette;
    final l = context.l10n;
    final others = state.otherQuotes;
    final owner = sessionIsOwner(context);
    final order = state.order;
    return [
      if (others.isNotEmpty)
        Container(
          key: const ValueKey('order-other-quotes'),
          decoration: BoxDecoration(
            color: p.surfaceAlt,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: p.line2),
          ),
          padding: const EdgeInsets.fromLTRB(14, 12, 14, 8),
          child:
              Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text(l.ordersQuotesOtherOpen(others.length),
                style:
                    context.type.label.copyWith(fontWeight: FontWeight.w700)),
            const SizedBox(height: 4),
            Text(l.ordersQuotesOtherOpenHint,
                style: context.type.caption.copyWith(height: 1.35)),
            const SizedBox(height: 8),
            OutlinedButton.icon(
              onPressed: () => _cancelOtherQuotes(context, state),
              icon:
                  Icon(Icons.layers_clear_outlined, size: 18, color: p.danger),
              label: Text(l.ordersQuotesCancelOthers,
                  style:
                      TextStyle(fontWeight: FontWeight.w800, color: p.danger)),
              style: OutlinedButton.styleFrom(
                  side: BorderSide(color: p.danger.withValues(alpha: .5))),
            ),
          ]),
        ),
      // Owner iptal edilmis kaydi islem gecmisi akisiyla yeniden aktif eder ya
      // da kalici siler (zincir + engeller onizlenir); "Teklifi sil" onlarda gizli.
      if (owner && order['status'] == 'cancelled')
        LifecycleActionsCard(
          key: const ValueKey('order-lifecycle'),
          module: 'order',
          id: '${order['id']}',
          status: '${order['status']}',
          label: '${order['code'] ?? ''}',
          onChanged: () => context.read<OrderDetailCubit>().load(silent: true),
          onDeleted: () => context.goOrders(),
        ),
      if (!owner && quoteDeletable(state.order))
        SizedBox(
          width: double.infinity,
          child: OutlinedButton.icon(
            key: const ValueKey('order-delete-quote'),
            onPressed: () => _deleteQuote(context),
            icon: Icon(Icons.delete_outline, size: 18, color: p.danger),
            label: Text(l.ordersQuotesDelete,
                style: TextStyle(fontWeight: FontWeight.w800, color: p.danger)),
            style: OutlinedButton.styleFrom(
                side: BorderSide(color: p.danger.withValues(alpha: .5))),
          ),
        ),
    ];
  }

  /// Iptal: onay penceresi etkisini anlatir (taslakta cari etkilenmez).
  Widget _cancelButton(BuildContext context, Map<String, dynamic> o,
      {required String label}) {
    final p = context.palette;
    return SizedBox(
      width: double.infinity,
      child: OutlinedButton.icon(
        onPressed: () => _setStatus(context, o, 'cancelled'),
        icon: Icon(Icons.close, size: 18, color: p.danger),
        label: Text(label,
            style: TextStyle(fontWeight: FontWeight.w800, color: p.danger)),
        style: OutlinedButton.styleFrom(
            side: BorderSide(color: p.danger.withValues(alpha: .5))),
      ),
    );
  }
}

/// Borcu olan (onayli/teslim) sipariste tahsilat/odeme girisi: form siparisle
/// dolu acilir (taksitleri secili). Kayit sonrasi siparis yenilenir.
Widget? _collectButton(BuildContext context, Map<String, dynamic> o) {
  final rem = o['remaining_amount'];
  final remaining = rem is num ? rem.toDouble() : (parseNum(rem) ?? 0);
  if (!orderOwesPayment((o['status'] ?? '').toString()) || remaining <= 0.005) {
    return null;
  }
  final purchase = (o['direction'] ?? '') == 'purchase';
  return FilledButton.icon(
    key: const ValueKey('order-collect'),
    onPressed: () async {
      final cubit = context.read<OrderDetailCubit>();
      final ok = await context.pushNewPayment(
          orderId: '${o['id']}', direction: purchase ? 'out' : 'in');
      if (ok == true) cubit.load(silent: true);
    },
    icon: const Icon(Icons.payments_outlined, size: 18),
    label: Text(
        purchase
            ? context.l10n.ordersDetailMakePayment
            : context.l10n.ordersDetailCollect,
        style: const TextStyle(fontWeight: FontWeight.w800)),
  );
}
