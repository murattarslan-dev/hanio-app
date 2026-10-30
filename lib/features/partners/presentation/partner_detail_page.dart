import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/network/api_error.dart';
import '../../../core/responsive/responsive_layout.dart' show isWide;
import '../../../core/router/route_reload.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/format.dart';
import '../../../core/widgets/hanio_ui.dart';
import '../../../core/widgets/location_picker.dart';
import '../../auth/logic/auth_cubit.dart';
import '../../entitlements/entitlements_module.dart';
import '../../orders/orders_module.dart';
import '../../payments/payments_module.dart';
import '../data/partner_insights.dart';
import '../data/partner_overdue.dart';
import '../data/partner_repository.dart';
import '../logic/partner_detail_cubit.dart';
import '../partners_module.dart';
import 'widgets/partner_contact_dialog.dart';
import 'widgets/partner_overdue_card.dart';
import 'widgets/partner_visuals.dart';
import 'widgets/payment_request_sheet.dart';

/// Partner detayi — tasarim prototipindeki kart duzeni.
/// Mobil: tek sutun. Web: geri baglantisi + 4'lu KPI + iki sutun.
class PartnerDetailPage extends StatelessWidget {
  const PartnerDetailPage({super.key, required this.id});
  final String id;

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => PartnerDetailCubit(PartnerRepository(), id),
      child: RouteReloadListener(
        onReappear: (ctx) => ctx.read<PartnerDetailCubit>().load(),
        child: _View(id: id),
      ),
    );
  }
}

class _View extends StatelessWidget {
  const _View({required this.id});
  final String id;

  // ------------------------------------------------------------ aksiyonlar
  /// Partner silinmez: pasife alinir / yeniden aktiflesir (onay penceresiyle).
  Future<void> _toggleActive(
      BuildContext context, Map<String, dynamic> partner) async {
    final p = context.palette;
    final cubit = context.read<PartnerDetailCubit>();
    final passive = isPassivePartner(partner);
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(passive
            ? 'Partner aktifleştirilsin mi?'
            : 'Partner pasife alınsın mı?'),
        content: Text(passive
            ? 'Partner yeniden teklif ve sipariş oluştururken listelenir.'
            : 'Pasif partner yeni teklif ve sipariş oluştururken listelenmez. Geçmiş siparişleri, '
                'cari hesabı ve teslimatları korunur; istediğinizde yeniden aktifleştirebilirsiniz.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Vazgeç')),
          FilledButton(
            style: passive
                ? null
                : FilledButton.styleFrom(backgroundColor: p.danger),
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(passive ? 'Aktifleştir' : 'Pasife al'),
          ),
        ],
      ),
    );
    if (ok != true || !context.mounted) return;
    final err = await cubit.setActive(passive);
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(err ??
            (passive ? 'Partner aktifleştirildi' : 'Partner pasife alındı'))));
  }

  Future<void> _editContact(BuildContext context,
      {Map<String, dynamic>? contact}) async {
    final body = await showPartnerContactDialog(context, contact: contact);
    if (body == null || !context.mounted) return;
    final repo = PartnerRepository();
    try {
      if (contact == null) {
        body['customer_id'] = id;
        await repo.createContact(body);
      } else {
        await repo.updateContact(contact['id'].toString(), body);
      }
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(apiErrorMessage(e))));
      }
      return;
    }
    if (context.mounted) context.read<PartnerDetailCubit>().load();
  }

  Future<void> _deleteContact(
      BuildContext context, Map<String, dynamic> contact) async {
    final ok = await confirmDelete(
      context,
      title: 'Kişi silinsin mi?',
      message: '${contact['name'] ?? 'Bu kişi'} bu firmadan kaldırılacak.',
    );
    if (!ok || !context.mounted) return;
    try {
      await PartnerRepository().deleteContact(contact['id'].toString());
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(apiErrorMessage(e))));
      }
      return;
    }
    if (context.mounted) context.read<PartnerDetailCubit>().load();
  }

  /// "Ödeme iste": satirin siparisine ait tum gecikmis taksitlerle hatirlatma
  /// sheet'i. Imzadaki temsilci adi oturumdaki kullanicidir.
  void _requestPayment(
      BuildContext context, PartnerDetailState s, PartnerOverdueInstallment t) {
    String sender = '';
    try {
      sender = context.read<AuthCubit>().state.user?.name ?? '';
    } catch (_) {
      // AuthCubit yok (test) — imza yalniz sirket adiyla
    }
    showPaymentRequestSheet(
      context,
      partner: s.partner,
      contacts: s.contacts,
      installments: s.overdue.ofOrder(t.orderId),
      senderName: sender,
    );
  }

  // ------------------------------------------------------------ iskelet
  @override
  Widget build(BuildContext context) {
    return BlocBuilder<PartnerDetailCubit, PartnerDetailState>(
      builder: (context, state) {
        final wide = isWide(context);
        final body = switch (state.status) {
          PartnerDetailStatus.loading =>
            const Center(child: CircularProgressIndicator()),
          PartnerDetailStatus.error => HanioError(
              message: state.error,
              onRetry: () => context.read<PartnerDetailCubit>().load()),
          PartnerDetailStatus.loaded =>
            wide ? _web(context, state) : _mobile(context, state),
        };
        if (wide) {
          return ListView(
            padding: const EdgeInsets.fromLTRB(24, 20, 24, 44),
            children: [
              _BackLink(onTap: () => context.goPartners()),
              const SizedBox(height: 14),
              body,
            ],
          );
        }
        return Scaffold(body: body);
      },
    );
  }

  Widget _mobile(BuildContext context, PartnerDetailState s) {
    return HanioBody(children: [
      _HeaderCard(
          id: id,
          partner: s.partner,
          overdue: s.overdue.isNotEmpty,
          onToggleActive: () => _toggleActive(context, s.partner)),
      _kpis(context, s, columns: 2),
      _collectActions(context, s),
      if (s.overdue.isNotEmpty)
        PartnerOverdueCard(
            overdue: s.overdue,
            onRequest: (t) => _requestPayment(context, s, t)),
      _InfoCard(partner: s.partner),
      _LocationCard(partner: s.partner),
      _ContactsCard(
        contacts: s.contacts,
        addLabel: 'Ekle',
        onAdd: () => _editContact(context),
        onEdit: (c) => _editContact(context, contact: c),
        onDelete: (c) => _deleteContact(context, c),
      ),
      if (_isCustomer(s))
        CustomerEntitlementsCard(
          customerId: id,
          reloadKey: s.partner,
          onDelivered: () => context.read<PartnerDetailCubit>().load(),
        ),
      _PaymentsCard(payments: s.insights.payments),
      _TopProductsCard(products: s.insights.topProducts),
      _RecentOrdersCard(customerId: id, orders: s.insights.recentOrders),
    ]);
  }

  /// Tahsilat girisi (form bu cariyle dolu acilir) ve tahsilat takibi.
  /// Yalniz tedarikci olan partnerde odeme (out) formu acilir.
  Widget _collectActions(BuildContext context, PartnerDetailState s) {
    final supplierOnly = !_isCustomer(s) && s.partner['is_supplier'] == true;
    return Row(children: [
      Expanded(
        child: FilledButton.icon(
          key: const ValueKey('partner-collect'),
          onPressed: () async {
            final cubit = context.read<PartnerDetailCubit>();
            final ok = await context.pushNewPayment(
                customerId: id, direction: supplierOnly ? 'out' : null);
            if (ok == true) cubit.load();
          },
          icon: const Icon(Icons.payments_outlined, size: 18),
          label: Text(supplierOnly ? 'Ödeme yap' : 'Tahsilat al'),
        ),
      ),
      const SizedBox(width: 10),
      Expanded(
        child: OutlinedButton.icon(
          onPressed: () => context.goCollections(),
          icon: const Icon(Icons.event_note_outlined, size: 18),
          label: const Text('Tahsilat takibi'),
        ),
      ),
    ]);
  }

  /// Haklar karti yalniz musteri rolundeki partnerlerde (tedarikcide anlamsiz).
  static bool _isCustomer(PartnerDetailState s) =>
      s.partner['is_customer'] != false;

  Widget _web(BuildContext context, PartnerDetailState s) {
    final left = <Widget>[
      _collectActions(context, s),
      if (s.overdue.isNotEmpty)
        PartnerOverdueCard(
            overdue: s.overdue,
            onRequest: (t) => _requestPayment(context, s, t)),
      if (_isCustomer(s))
        CustomerEntitlementsCard(
          customerId: id,
          reloadKey: s.partner,
          onDelivered: () => context.read<PartnerDetailCubit>().load(),
        ),
      _ContactsCard(
        contacts: s.contacts,
        addLabel: 'Kişi Ekle',
        onAdd: () => _editContact(context),
        onEdit: (c) => _editContact(context, contact: c),
        onDelete: (c) => _deleteContact(context, c),
      ),
      _PaymentsCard(payments: s.insights.payments),
      _TopProductsCard(products: s.insights.topProducts),
      _RecentOrdersCard(customerId: id, orders: s.insights.recentOrders),
    ];
    final right = <Widget>[
      _InfoCard(partner: s.partner),
      _LocationCard(partner: s.partner),
    ];

    return Column(children: [
      _HeaderCard(
          id: id,
          partner: s.partner,
          overdue: s.overdue.isNotEmpty,
          wide: true,
          onToggleActive: () => _toggleActive(context, s.partner)),
      const SizedBox(height: 14),
      _kpis(context, s, columns: 4),
      const SizedBox(height: 16),
      LayoutBuilder(builder: (context, c) {
        // Prototip: sol sutun min 340, sag sutun min 280 → altinda tek sutun.
        if (c.maxWidth < 660) return _stack([...left, ...right]);
        return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Expanded(flex: 16, child: _stack(left)),
          const SizedBox(width: 16),
          Expanded(flex: 10, child: _stack(right)),
        ]);
      }),
    ]);
  }

  static Widget _stack(List<Widget> cards) => Column(children: [
        for (var i = 0; i < cards.length; i++) ...[
          cards[i],
          if (i != cards.length - 1) const SizedBox(height: 16),
        ],
      ]);

  Widget _kpis(BuildContext context, PartnerDetailState s,
      {required int columns}) {
    final p = context.palette;
    final net = PartnerNet.of(s.partner);
    final i = s.insights;
    return HanioKpiGrid(columns: columns, tiles: [
      HanioKpiTile(
          label: 'Net Bakiye', value: net.text, valueColor: net.color(p)),
      HanioKpiTile(label: '12 Ay Ciro', value: tlCompact(i.revenue12m)),
      HanioKpiTile(label: 'Sipariş Adedi', value: '${i.orderCount}'),
      HanioKpiTile(
          label: 'Ort. Tahsilat',
          value:
              i.avgCollectionDays == null ? '—' : '${i.avgCollectionDays} gün'),
    ]);
  }
}

// =========================================================== parcalar

class _BackLink extends StatelessWidget {
  const _BackLink({required this.onTap});
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Align(
      alignment: Alignment.centerLeft,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(8),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            Icon(Icons.arrow_back, size: 17, color: p.ink2),
            const SizedBox(width: 7),
            Text('Partnerler',
                style: TextStyle(
                    fontSize: 14, fontWeight: FontWeight.w700, color: p.ink2)),
          ]),
        ),
      ),
    );
  }
}

/// Prototip baslik karti. Mobilde ortalanmis yigin, webde tek satir.
class _HeaderCard extends StatelessWidget {
  const _HeaderCard({
    required this.id,
    required this.partner,
    required this.overdue,
    required this.onToggleActive,
    this.wide = false,
  });

  final String id;
  final Map<String, dynamic> partner;
  final bool overdue;
  final VoidCallback onToggleActive;
  final bool wide;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final name = (partner['name'] ?? '').toString();
    final sub = _subtitle(partner);
    final chips = <Widget>[
      ...partnerRoleChips(partner),
      if (overdue) const PartnerDebtorChip(),
    ];

    final edit = HanioButton('Düzenle',
        icon: Icons.edit_outlined,
        expand: !wide,
        onPressed: () => context.goEditPartner(id));
    final more = _MoreMenu(
        passive: isPassivePartner(partner), onToggleActive: onToggleActive);

    if (wide) {
      return HanioCard(
        padding: const EdgeInsets.symmetric(horizontal: 26, vertical: 22),
        child: Row(children: [
          HanioAvatar(name, size: 60),
          const SizedBox(width: 18),
          Flexible(
            child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                          fontSize: 22,
                          fontWeight: FontWeight.w800,
                          letterSpacing: -0.3,
                          color: p.onSurface)),
                  if (sub.isNotEmpty) ...[
                    const SizedBox(height: 2),
                    Text(sub, style: TextStyle(fontSize: 14, color: p.ink3)),
                  ],
                ]),
          ),
          const SizedBox(width: 14),
          Wrap(spacing: 7, runSpacing: 6, children: chips),
          const Spacer(),
          edit,
          const SizedBox(width: 10),
          more,
        ]),
      );
    }

    return HanioCard(
      padding: const EdgeInsets.all(20),
      child: Column(children: [
        HanioAvatar(name, size: 64),
        const SizedBox(height: 10),
        Text(name,
            textAlign: TextAlign.center,
            style: TextStyle(
                fontSize: 19, fontWeight: FontWeight.w800, color: p.onSurface)),
        if (sub.isNotEmpty) ...[
          const SizedBox(height: 2),
          Text(sub, style: TextStyle(fontSize: 13, color: p.ink3)),
        ],
        if (chips.isNotEmpty) ...[
          const SizedBox(height: 10),
          Wrap(
              spacing: 7,
              runSpacing: 6,
              alignment: WrapAlignment.center,
              children: chips),
        ],
        const SizedBox(height: 14),
        Row(children: [
          Expanded(child: edit),
          const SizedBox(width: 10),
          more,
        ]),
      ]),
    );
  }

  static String _subtitle(Map<String, dynamic> m) {
    final person = [m['first_name'], m['last_name']]
        .where((e) => (e ?? '').toString().trim().isNotEmpty)
        .join(' ')
        .trim();
    final parts = [
      if ((m['category'] ?? '').toString().isNotEmpty) m['category'].toString(),
      if (person.isNotEmpty) person,
      if ((m['city'] ?? '').toString().isNotEmpty) m['city'].toString(),
    ];
    return parts.join(' · ');
  }
}

class _MoreMenu extends StatelessWidget {
  const _MoreMenu({required this.passive, required this.onToggleActive});
  final bool passive;
  final VoidCallback onToggleActive;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Material(
      color: p.surfaceAlt,
      borderRadius: BorderRadius.circular(11),
      child: PopupMenuButton<String>(
        tooltip: 'Diğer işlemler',
        position: PopupMenuPosition.under,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        onSelected: (v) {
          if (v == 'toggle') onToggleActive();
        },
        itemBuilder: (_) => [
          PopupMenuItem(
            value: 'toggle',
            child: Row(children: [
              Icon(passive ? Icons.check_circle_outline : Icons.block,
                  size: 18, color: passive ? p.primary : p.danger),
              const SizedBox(width: 10),
              Text(passive ? 'Aktifleştir' : 'Pasife al',
                  style: TextStyle(
                      color: passive ? p.primary : p.danger,
                      fontWeight: FontWeight.w700)),
            ]),
          ),
        ],
        child: Container(
          width: 44,
          height: 44,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(11),
            border: Border.all(color: p.line2),
          ),
          child: Icon(Icons.more_horiz, size: 18, color: p.ink2),
        ),
      ),
    );
  }
}

/// "Bağlantılar" karti.
class _ContactsCard extends StatelessWidget {
  const _ContactsCard({
    required this.contacts,
    required this.addLabel,
    required this.onAdd,
    required this.onEdit,
    required this.onDelete,
  });

  final List<Map<String, dynamic>> contacts;
  final String addLabel;
  final VoidCallback onAdd;
  final ValueChanged<Map<String, dynamic>> onEdit;
  final ValueChanged<Map<String, dynamic>> onDelete;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return HanioCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        PartnerSectionHeader(
          label: 'Bağlantılar',
          count: contacts.length,
          trailing: PartnerTintButton(
              label: addLabel,
              icon: Icons.person_add_alt_1_outlined,
              onPressed: onAdd),
        ),
        if (contacts.isEmpty)
          Container(
            width: double.infinity,
            margin: const EdgeInsets.only(top: 10),
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(HanioScale.boxRadius),
              border: Border.all(color: p.line2, style: BorderStyle.solid),
            ),
            child: Text(
              'Bu firmada kayıtlı kişi yok. “$addLabel” ile iletişim kurulacak kişileri ekleyin.',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 13, color: p.ink3),
            ),
          )
        else
          for (var i = 0; i < contacts.length; i++)
            _row(context, contacts[i], i != contacts.length - 1),
      ]),
    );
  }

  Widget _row(BuildContext context, Map<String, dynamic> c, bool divider) {
    final p = context.palette;
    final phone = (c['phone'] ?? '').toString();
    final email = (c['email'] ?? '').toString();
    final role = (c['title'] ?? '').toString();
    return Container(
      decoration: divider
          ? BoxDecoration(border: Border(bottom: BorderSide(color: p.line)))
          : null,
      padding: const EdgeInsets.symmetric(vertical: 11),
      child: Row(children: [
        Container(
          width: 36,
          height: 36,
          alignment: Alignment.center,
          decoration: BoxDecoration(
              color: p.primaryTint, borderRadius: BorderRadius.circular(11)),
          child:
              Icon(Icons.phone_in_talk_outlined, size: 16, color: p.primaryInk),
        ),
        const SizedBox(width: 11),
        Expanded(
          child:
              Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text((c['name'] ?? '').toString(),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 14,
                    color: p.onSurface)),
            Text(role.isEmpty ? 'İlgili kişi' : role,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: 12, color: p.ink3)),
            if (phone.isNotEmpty) ...[
              const SizedBox(height: 2),
              Text(phone, style: TextStyle(fontSize: 12.5, color: p.ink2)),
            ],
            if (email.isNotEmpty) ...[
              const SizedBox(height: 1),
              Text(email,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 12, color: p.ink3)),
            ],
          ]),
        ),
        const SizedBox(width: 8),
        PartnerIconButton(
            icon: Icons.edit_outlined, onPressed: () => onEdit(c)),
        const SizedBox(width: 6),
        PartnerIconButton(
            icon: Icons.delete_outline,
            danger: true,
            onPressed: () => onDelete(c)),
      ]),
    );
  }
}

/// "Bize Ödemeler" karti: toplam + degisim + aylik cubuklar + son odemeler.
/// Kaynak: GET /payments?customer_id=... (direction = in).
class _PaymentsCard extends StatelessWidget {
  const _PaymentsCard({required this.payments});

  final PartnerPayments payments;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final delta = payments.deltaPercent;
    final entries = payments.recent;
    return HanioCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          const HanioSectionLabel('Bize Ödemeler'),
          const Spacer(),
          Text('Son ${payments.months.length} ay',
              style: TextStyle(fontSize: 13, color: p.ink3)),
        ]),
        const SizedBox(height: 10),
        Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
          Flexible(
            child: Text(tl(payments.total),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                    fontSize: 26,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.5,
                    color: p.onSurface)),
          ),
          const SizedBox(width: 12),
          Padding(
            padding: const EdgeInsets.only(bottom: 3),
            child: HanioChip('${delta >= 0 ? '+' : '−'}%${delta.abs().round()}',
                tone: delta >= 0 ? HanioTone.teal : HanioTone.danger),
          ),
        ]),
        const SizedBox(height: 18),
        PartnerBarChart(bars: payments.months),
        const SizedBox(height: 16),
        const HanioSectionLabel('Son ödemeler'),
        if (entries.isEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 10),
            child: Text('Tahsilat kaydı yok.',
                style: TextStyle(fontSize: 13, color: p.ink3)),
          )
        else
          for (var i = 0; i < entries.length; i++)
            _entryRow(context, entries[i], i != entries.length - 1),
      ]),
    );
  }

  Widget _entryRow(BuildContext context, PartnerPaymentEntry e, bool divider) {
    final p = context.palette;
    return Container(
      decoration: divider
          ? BoxDecoration(border: Border(bottom: BorderSide(color: p.line)))
          : null,
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Row(children: [
        Container(
          width: 34,
          height: 34,
          alignment: Alignment.center,
          decoration: BoxDecoration(
              color: p.primaryTint, borderRadius: BorderRadius.circular(10)),
          child: Icon(Icons.south_west, size: 16, color: p.primaryInk),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Text(_date(e.date),
              style: TextStyle(fontSize: 13.5, color: p.ink2)),
        ),
        Text(tl(e.amount),
            style: TextStyle(
                fontWeight: FontWeight.w800,
                fontSize: 14,
                color: p.primaryInk)),
      ]),
    );
  }

  static String _date(DateTime d) {
    const m = [
      'Oca',
      'Şub',
      'Mar',
      'Nis',
      'May',
      'Haz',
      'Tem',
      'Ağu',
      'Eyl',
      'Eki',
      'Kas',
      'Ara'
    ];
    return '${d.day} ${m[d.month - 1]} ${d.year}';
  }
}

/// "En Çok Aldığı Ürünler" karti — GET /customers/:id/top-products.
class _TopProductsCard extends StatelessWidget {
  const _TopProductsCard({required this.products});
  final List<PartnerTopProduct> products;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    if (products.isEmpty) {
      return HanioSectionCard(
        label: 'En Çok Aldığı Ürünler',
        child: Text('Henüz teslim edilmiş ürün yok.',
            style: TextStyle(fontSize: 13, color: p.ink3)),
      );
    }
    final maxQ =
        products.map((e) => e.quantity).reduce((a, b) => a > b ? a : b);
    return HanioSectionCard(
      label: 'En Çok Aldığı Ürünler',
      child: Column(children: [
        for (var i = 0; i < products.length; i++) ...[
          PartnerProductBar(
            name: products[i].name,
            quantity: products[i].quantity,
            ratio: maxQ <= 0 ? 0 : products[i].quantity / maxQ,
            top: i == 0,
          ),
          if (i != products.length - 1) const SizedBox(height: 15),
        ],
      ]),
    );
  }
}

/// "Son Siparişler" karti — GET /orders?customer_id=... (created_at DESC, ilk 3).
/// "Tümü" siparis listesini bu musteriyle filtreli acar.
class _RecentOrdersCard extends StatelessWidget {
  const _RecentOrdersCard({required this.customerId, required this.orders});
  final String customerId;
  final List<PartnerRecentOrder> orders;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return HanioCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          const HanioSectionLabel('Son Siparişler'),
          const Spacer(),
          InkWell(
            onTap: () => context.goOrders(customerId: customerId),
            borderRadius: BorderRadius.circular(6),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
              child: Text('Tümü',
                  style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: p.primary)),
            ),
          ),
        ]),
        if (orders.isEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 10),
            child: Text('Sipariş kaydı yok.',
                style: TextStyle(fontSize: 13, color: p.ink3)),
          )
        else
          for (var i = 0; i < orders.length; i++)
            _row(context, orders[i], i != orders.length - 1),
      ]),
    );
  }

  Widget _row(BuildContext context, PartnerRecentOrder o, bool divider) {
    final p = context.palette;
    final tone = switch (o.tone) {
      OrderTone.teal => HanioTone.teal,
      OrderTone.amber => HanioTone.amber,
      OrderTone.danger => HanioTone.danger,
      OrderTone.neutral => HanioTone.neutral,
    };
    return InkWell(
      onTap: o.id.isEmpty ? null : () => context.goOrderDetail(o.id),
      child: Container(
        decoration: divider
            ? BoxDecoration(border: Border(bottom: BorderSide(color: p.line)))
            : null,
        padding: const EdgeInsets.symmetric(vertical: 12),
        child: Row(children: [
          Container(
            width: 38,
            height: 38,
            alignment: Alignment.center,
            decoration: BoxDecoration(
                color: p.surfaceAlt, borderRadius: BorderRadius.circular(11)),
            child: Icon(Icons.receipt_long_outlined, size: 17, color: p.ink2),
          ),
          const SizedBox(width: 13),
          Expanded(
            child:
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(o.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 14.5,
                      color: p.onSurface)),
              if (o.subtitle.isNotEmpty)
                Text(o.subtitle,
                    style: TextStyle(fontSize: 12.5, color: p.ink3)),
            ]),
          ),
          const SizedBox(width: 8),
          Text(tl(o.amount),
              style: TextStyle(
                  fontWeight: FontWeight.w800,
                  fontSize: 14.5,
                  color: p.onSurface)),
          const SizedBox(width: 10),
          HanioChip(o.status, tone: tone),
        ]),
      ),
    );
  }
}

/// "İletişim & Bilgiler" karti — gercek partner alanlari.
class _InfoCard extends StatelessWidget {
  const _InfoCard({required this.partner});
  final Map<String, dynamic> partner;

  @override
  Widget build(BuildContext context) {
    final m = partner;
    final cityDistrict = [m['city'], m['district']]
        .where((e) => (e ?? '').toString().trim().isNotEmpty)
        .join(' · ');
    final rows = <(IconData, String, String)>[
      (Icons.phone_outlined, 'Telefon', (m['phone'] ?? '').toString()),
      (Icons.chat_bubble_outline, 'WhatsApp', (m['whatsapp'] ?? '').toString()),
      (Icons.mail_outline, 'E-posta', (m['email'] ?? '').toString()),
      (Icons.language, 'Web', (m['website'] ?? '').toString()),
      (Icons.map_outlined, 'Şehir / İlçe', cityDistrict),
      (Icons.calendar_today_outlined, 'Kuruluş', _date(m['birth_date'])),
      (
        Icons.receipt_long_outlined,
        'Vergi No',
        (m['tax_number'] ?? '').toString()
      ),
      (
        Icons.business_outlined,
        'Vergi Dairesi',
        (m['tax_office'] ?? '').toString()
      ),
    ].where((r) => r.$3.isNotEmpty).toList();

    final p = context.palette;
    return HanioSectionCard(
      label: 'İletişim & Bilgiler',
      child: rows.isEmpty
          ? Text('İletişim bilgisi girilmemiş.',
              style: TextStyle(fontSize: 13, color: p.ink3))
          : Column(children: [
              for (var i = 0; i < rows.length; i++)
                HanioInfoRow(
                    icon: rows[i].$1,
                    label: rows[i].$2,
                    value: rows[i].$3,
                    divider: i != rows.length - 1),
            ]),
    );
  }

  static String _date(dynamic v) {
    final raw = (v ?? '').toString();
    if (raw.isEmpty) return '';
    final d = DateTime.tryParse(raw);
    if (d == null) return '';
    String two(int n) => n.toString().padLeft(2, '0');
    return '${two(d.day)}.${two(d.month)}.${d.year}';
  }
}

/// "Konum" karti — lat/lng varsa harita onizlemesi, yoksa adres kutusu.
class _LocationCard extends StatelessWidget {
  const _LocationCard({required this.partner});
  final Map<String, dynamic> partner;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final lat = parseNum(partner['lat']);
    final lng = parseNum(partner['lng']);
    final addr = [partner['address'], partner['district'], partner['city']]
        .where((e) => (e ?? '').toString().trim().isNotEmpty)
        .join(', ');

    if (lat == null || lng == null) {
      return HanioSectionCard(
        label: 'Konum',
        child: Text(addr.isEmpty ? 'Konum işaretlenmemiş.' : addr,
            style: TextStyle(
                fontSize: 13.5, color: addr.isEmpty ? p.ink3 : p.ink2)),
      );
    }

    return HanioSectionCard(
      label: 'Konum',
      child: Stack(children: [
        LocationPreview(lat: lat, lng: lng, height: 150),
        if (addr.isNotEmpty)
          Positioned(
            left: 10,
            bottom: 10,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
              decoration: BoxDecoration(
                color: p.surface,
                borderRadius: BorderRadius.circular(8),
                boxShadow: p.shadowSm,
              ),
              child: Text(addr,
                  style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: p.onSurface)),
            ),
          ),
      ]),
    );
  }
}
