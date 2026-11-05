import 'package:flutter/material.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/format.dart';
import '../../../../core/widgets/barcode_scanner.dart';
import '../../../../core/widgets/hanio_ui.dart';
import '../../logic/return_math.dart';

double _d(dynamic v) =>
    v is num ? v.toDouble() : double.tryParse('${v ?? ''}') ?? 0;

String _iso(DateTime d) =>
    '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

/// API tarih bicimi (YYYY-MM-DD).
String returnDateParam(DateTime d) => _iso(d);

/// Siparisin iade edilebilir bir kalemi (GET /returns/returnable items[]).
class OrderItemLine {
  OrderItemLine(this.item);

  final Map<String, dynamic> item;
  final TextEditingController qtyC = TextEditingController();
  final TextEditingController serialC = TextEditingController();

  /// Kategori kaleminde iade edilen gercek urun.
  String? productId;

  String get id => '${item['order_item_id']}';
  String get name => '${item['name'] ?? ''}'.isEmpty
      ? (item['category'] ?? 'Kalem').toString()
      : '${item['name']}';
  String get tracking => '${item['tracking'] ?? 'none'}';
  bool get isCategory => item['category'] != null && item['product_id'] == null;
  double get returnable => _d(item['returnable']);
  double get qty => double.tryParse(unformatInput(qtyC.text)) ?? 0;
  double get total =>
      lineGross(_d(item['unit_price']), qty, _d(item['tax_rate']));
  String? get error => qtyError(qty, returnable);

  List<Map<String, dynamic>> get deliveredProducts => [
        for (final p in (item['delivered_products'] as List? ?? const []))
          Map<String, dynamic>.from(p as Map)
      ];

  /// Kategori kaleminde tek urun teslim edildiyse otomatik secilir.
  void autoPick() {
    if (isCategory && productId == null && deliveredProducts.length == 1) {
      productId = '${deliveredProducts.first['product_id']}';
    }
  }

  /// [pid] bu kaleme ait mi (urunlu kalem ya da kategoride teslim edilmis).
  bool matches(String pid) =>
      '${item['product_id']}' == pid ||
      deliveredProducts.any((p) => '${p['product_id']}' == pid);

  Map<String, dynamic> toJson() => {
        'direction': 'in',
        'order_item_id': id,
        'quantity': qty,
        if (isCategory && productId != null) 'product_id': productId,
        if (serialsFromText(serialC.text, tracking, qty).isNotEmpty)
          'serials': serialsFromText(serialC.text, tracking, qty),
      };

  void dispose() {
    qtyC.dispose();
    serialC.dispose();
  }
}

/// Siparise bagli olmayan urun satiri (degisimde alinan ya da verilen).
class FreeLine {
  FreeLine(this.product, {required this.out, required double unitPrice}) {
    qtyC.text = '1';
    priceC.text = numToInput(round2(unitPrice));
    taxC.text = numToInput(_d(product['tax_rate']));
  }

  final Map<String, dynamic> product;
  final bool out;
  final TextEditingController qtyC = TextEditingController();
  final TextEditingController priceC = TextEditingController();
  final TextEditingController taxC = TextEditingController();
  final TextEditingController serialC = TextEditingController();

  String get name => '${product['name'] ?? ''}';
  String get tracking => '${product['tracking'] ?? 'none'}';
  double get qty => double.tryParse(unformatInput(qtyC.text)) ?? 0;
  double get unitPrice => double.tryParse(unformatInput(priceC.text)) ?? 0;
  double get taxRate => double.tryParse(unformatInput(taxC.text)) ?? 0;
  double get total => lineGross(unitPrice, qty, taxRate);

  Map<String, dynamic> toJson() => {
        'direction': out ? 'out' : 'in',
        'product_id': '${product['id']}',
        'name_snapshot': name,
        'quantity': qty,
        'unit_price': unitPrice,
        'tax_rate': taxRate,
        if (serialsFromText(serialC.text, tracking, qty).isNotEmpty)
          'serials': serialsFromText(serialC.text, tracking, qty),
      };

  void dispose() {
    qtyC.dispose();
    priceC.dispose();
    taxC.dispose();
    serialC.dispose();
  }
}

/// Sayi alani (binlik ayracli).
Widget numInput(TextEditingController c,
        {String? hint, VoidCallback? onChanged, Key? key, String? suffix}) =>
    TextField(
      key: key,
      controller: c,
      keyboardType: const TextInputType.numberWithOptions(decimal: true),
      inputFormatters: [ThousandsInputFormatter()],
      decoration:
          InputDecoration(hintText: hint, isDense: true, suffixText: suffix),
      onChanged: (_) => onChanged?.call(),
    );

/// Seri/lot alani (yalniz takipli urunde). Barkod dugmesi: seri takipte
/// surekli okutma her seriyi listeye ekler; lotta tek okutma parti no yazar.
Widget serialInput(
    BuildContext context, String tracking, TextEditingController c,
    {required bool required, Key? key, VoidCallback? onChanged}) {
  final serial = tracking == 'serial';
  final label = serial ? 'Seri no' : 'Lot no';
  final hint = serial ? 'Virgülle ayırın ya da okutun' : 'Parti numarası';

  Future<void> scan() async {
    if (serial) {
      await showContinuousScanner(context, title: 'Seri no okut',
          onCode: (code) async {
        final r = appendSerial(c.text, scannedTrackingValue(code, 'serial'));
        if (r.error != null) return r.error;
        c.text = r.text;
        onChanged?.call();
        return null;
      });
    } else {
      final code = await showBarcodeScanner(context);
      if (code == null || code.trim().isEmpty) return;
      c.text = scannedTrackingValue(code, 'lot');
      onChanged?.call();
    }
  }

  return HanioField(
    label: required ? '$label (zorunlu)' : '$label (isteğe bağlı)',
    child: TextField(
        key: key,
        controller: c,
        onChanged: (_) => onChanged?.call(),
        decoration: InputDecoration(
            hintText: hint,
            isDense: true,
            suffixIcon: IconButton(
                tooltip: serial ? 'Seri no okut' : 'Lot no okut',
                icon: const Icon(Icons.qr_code_scanner, size: 20),
                onPressed: scan))),
  );
}

/// Siparis kaleminin iade karti: miktar, kategori urunu, seri/lot.
class OrderItemLineCard extends StatelessWidget {
  const OrderItemLineCard(
      {super.key,
      required this.line,
      required this.currency,
      required this.onChanged});

  final OrderItemLine line;
  final String currency;
  final VoidCallback onChanged;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final it = line.item;
    final none = line.returnable <= 0;
    final err = line.qty > 0 ? line.error : null;
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(13),
      decoration: BoxDecoration(
        color: none ? p.surfaceAlt : p.surface,
        borderRadius: BorderRadius.circular(HanioScale.boxRadius),
        border: Border.all(
            color:
                err != null ? p.danger : (line.qty > 0 ? p.primary : p.line2)),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Expanded(
            child:
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(line.name,
                  style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w800,
                      color: none ? p.ink3 : p.onSurface)),
              const SizedBox(height: 3),
              Text(
                'Teslim ${qty(it['delivered'])} · İade ${qty(it['returned'])} · '
                'Birim ${money(it['unit_gross'], currency: currency)}',
                style: TextStyle(fontSize: 12, color: p.ink3),
              ),
            ]),
          ),
          const SizedBox(width: 10),
          if (none)
            Text('İade edilemez',
                style: TextStyle(
                    fontSize: 12, fontWeight: FontWeight.w700, color: p.ink3))
          else
            SizedBox(
              width: 96,
              child: numInput(line.qtyC,
                  hint: '0 / ${qty(line.returnable)}',
                  onChanged: onChanged,
                  key: ValueKey('qty-${line.id}')),
            ),
        ]),
        if (err != null) ...[
          const SizedBox(height: 6),
          Text(err,
              style: TextStyle(
                  fontSize: 12, color: p.danger, fontWeight: FontWeight.w700)),
        ],
        if (!none && line.qty > 0) ...[
          if (line.isCategory) ...[
            const SizedBox(height: 10),
            HanioField(
              label: 'İade edilen ürün (${it['category']})',
              child: DropdownButtonFormField<String>(
                initialValue: line.productId,
                isExpanded: true,
                style:
                    TextStyle(fontSize: 14, color: context.palette.onSurface),
                icon: Icon(Icons.expand_more,
                    size: 20, color: context.palette.ink3),
                decoration:
                    const InputDecoration(hintText: 'Seçin…', isDense: true),
                items: [
                  for (final d in line.deliveredProducts)
                    DropdownMenuItem(
                        value: '${d['product_id']}',
                        child: Text(
                            '${d['name']} (teslim ${qty(d['quantity'])})')),
                ],
                onChanged: (v) {
                  line.productId = v;
                  onChanged();
                },
              ),
            ),
          ],
          if (line.tracking != 'none') ...[
            const SizedBox(height: 10),
            serialInput(context, line.tracking, line.serialC,
                required: false, onChanged: onChanged),
          ],
          const SizedBox(height: 8),
          Align(
            alignment: Alignment.centerRight,
            child: Text(money(line.total, currency: currency),
                style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w800,
                    color: p.primaryInk)),
          ),
        ],
      ]),
    );
  }
}

/// Serbest urun satiri karti: miktar, KDV haric birim fiyat, KDV, seri/lot.
class FreeLineCard extends StatelessWidget {
  const FreeLineCard(
      {super.key,
      required this.line,
      required this.currency,
      required this.onChanged,
      required this.onRemove});

  final FreeLine line;
  final String currency;
  final VoidCallback onChanged;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(13),
      decoration: BoxDecoration(
        color: p.surface,
        borderRadius: BorderRadius.circular(HanioScale.boxRadius),
        border: Border.all(color: p.line2),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Icon(line.out ? Icons.north_east : Icons.south_west,
              size: 16, color: line.out ? p.accentInk : p.primaryInk),
          const SizedBox(width: 6),
          Expanded(
              child: Text(line.name,
                  style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w800,
                      color: p.onSurface))),
          IconButton(
            tooltip: 'Kaldır',
            visualDensity: VisualDensity.compact,
            icon: Icon(Icons.close, size: 18, color: p.ink3),
            onPressed: onRemove,
          ),
        ]),
        const SizedBox(height: 6),
        // Etiketler farkli satir sayisina sarabilir; alanlar altta hizalansin.
        Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
          Expanded(
              flex: 2,
              child: HanioField(
                  label: 'Miktar',
                  child: numInput(line.qtyC, onChanged: onChanged))),
          const SizedBox(width: 8),
          Expanded(
              flex: 3,
              child: HanioField(
                  label: 'Birim fiyat (KDV hariç)',
                  child: numInput(line.priceC,
                      onChanged: onChanged, suffix: currency))),
          const SizedBox(width: 8),
          Expanded(
              flex: 2,
              child: HanioField(
                  label: 'KDV %',
                  child: numInput(line.taxC, onChanged: onChanged))),
        ]),
        if (line.tracking != 'none') ...[
          const SizedBox(height: 10),
          serialInput(context, line.tracking, line.serialC,
              required: line.out, onChanged: onChanged),
        ],
        const SizedBox(height: 8),
        Align(
          alignment: Alignment.centerRight,
          child: Text(money(line.total, currency: currency),
              style: TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w800,
                  color: line.out ? p.accentInk : p.primaryInk)),
        ),
      ]),
    );
  }
}

/// Ozet satiri (etiket + tutar).
Widget summaryRow(BuildContext context, String label, String value,
    {bool strong = false, Color? color}) {
  final p = context.palette;
  return Padding(
    padding: const EdgeInsets.symmetric(vertical: 4),
    child: Row(children: [
      Expanded(
          child: Text(label,
              style: TextStyle(
                  fontSize: strong ? 14 : 13,
                  fontWeight: strong ? FontWeight.w800 : FontWeight.w600,
                  color: p.ink2))),
      Text(value,
          style: TextStyle(
              fontSize: strong ? 15 : 13.5,
              fontWeight: FontWeight.w800,
              color: color ?? p.onSurface)),
    ]),
  );
}

/// Bilgi kutusu (teal tint).
Widget infoBox(BuildContext context, String text,
    {IconData icon = Icons.info_outline}) {
  final p = context.palette;
  return Container(
    width: double.infinity,
    padding: const EdgeInsets.all(12),
    decoration: BoxDecoration(
        color: p.primaryTint, borderRadius: BorderRadius.circular(12)),
    child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Icon(icon, size: 18, color: p.primaryInk),
      const SizedBox(width: 8),
      Expanded(
          child: Text(text,
              style: TextStyle(fontSize: 12.5, color: p.primaryInk))),
    ]),
  );
}

/// Esit genislikte iki secenekli segment (Satis/Alis iadesi gibi).
Widget choiceSegment(BuildContext context, IconData icon, String label,
    bool selected, VoidCallback onTap,
    {Key? key}) {
  final p = context.palette;
  return Semantics(
    button: true,
    selected: selected,
    child: Material(
      color: Colors.transparent,
      child: InkWell(
        key: key,
        onTap: onTap,
        borderRadius: BorderRadius.circular(11),
        child: Container(
          constraints: const BoxConstraints(minHeight: 48),
          padding: const EdgeInsets.symmetric(vertical: 12),
          decoration: BoxDecoration(
            color: selected ? p.primary : p.surface,
            borderRadius: BorderRadius.circular(11),
            border: Border.all(color: selected ? p.primary : p.line2),
          ),
          child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            Icon(icon, size: 16, color: selected ? p.onPrimary : p.ink2),
            const SizedBox(width: 6),
            Flexible(
              child: Text(label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w800,
                      color: selected ? p.onPrimary : p.ink2)),
            ),
          ]),
        ),
      ),
    ),
  );
}

/// Kucuk secim cipi.
Widget choicePill(
    BuildContext context, String label, bool selected, VoidCallback onTap) {
  final p = context.palette;
  return Semantics(
    button: true,
    selected: selected,
    child: Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(999),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 11),
          decoration: BoxDecoration(
            color: selected ? p.primary : p.surface,
            borderRadius: BorderRadius.circular(999),
            border: Border.all(color: selected ? p.primary : p.line2),
          ),
          child: Text(label,
              style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w800,
                  color: selected ? p.onPrimary : p.ink2)),
        ),
      ),
    ),
  );
}

/// Kasa hareketi bolumu durumu (nakit iade ya da fark tahsilati).
class SettleState {
  bool enabled = false;
  final TextEditingController amountC = TextEditingController();
  String? accountId;
  String method = 'cash';

  double get amount => double.tryParse(unformatInput(amountC.text)) ?? 0;

  void dispose() => amountC.dispose();
}

/// Kasa bolumu: [incoming] true ise musteriden tahsilat (degisim farki),
/// false ise musteriye para iadesi. [max] islenebilecek en yuksek tutar.
class SettleSection extends StatelessWidget {
  const SettleSection({
    super.key,
    required this.state,
    required this.accounts,
    required this.max,
    required this.incoming,
    required this.currency,
    required this.onChanged,
    this.title,
    this.subtitle,
  });

  /// Varsayilan metinlerin yerine (orn. alis iadesinde tedarikciden tahsilat).
  final String? title;
  final String? subtitle;
  final SettleState state;
  final List<Map<String, dynamic>> accounts;
  final double max;
  final bool incoming;
  final String currency;
  final VoidCallback onChanged;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final title = this.title ??
        (incoming ? 'Farkı şimdi tahsil et' : 'Kasadan para iadesi yap');
    final over = state.enabled && state.amount > max + 0.005;
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      SwitchListTile(
        key: const ValueKey('settle-switch'),
        contentPadding: EdgeInsets.zero,
        value: state.enabled,
        title: Text(title,
            style: TextStyle(
                fontSize: 14, fontWeight: FontWeight.w800, color: p.onSurface)),
        subtitle: Text(
          subtitle ??
              (incoming
                  ? 'Kapatılmazsa fark müşterinin carisine borç yazılır.'
                  : 'Kapatılırsa tutar müşterinin carisinde alacak olarak kalır.'),
          style: TextStyle(fontSize: 12, color: p.ink3),
        ),
        onChanged: (v) {
          state.enabled = v;
          if (v && state.amount <= 0) state.amountC.text = numToInput(max);
          if (v && state.accountId == null && accounts.isNotEmpty) {
            state.accountId = '${accounts.first['id']}';
          }
          onChanged();
        },
      ),
      if (state.enabled) ...[
        const SizedBox(height: 6),
        HanioField(
          label: incoming ? 'Tahsil edilen tutar' : 'İade edilen tutar',
          child: numInput(state.amountC,
              onChanged: onChanged,
              suffix: currency,
              key: const ValueKey('settle-amount')),
        ),
        if (over) ...[
          const SizedBox(height: 4),
          Text('En fazla ${money(max, currency: currency)}',
              style: TextStyle(
                  fontSize: 12, color: p.danger, fontWeight: FontWeight.w700)),
        ],
        const SizedBox(height: 10),
        HanioField(
          label: 'Kasa / hesap',
          child: accounts.isEmpty
              ? Text('Tanımlı kasa yok', style: TextStyle(color: p.danger))
              : DropdownButtonFormField<String>(
                  initialValue: state.accountId,
                  isExpanded: true,
                  style:
                      TextStyle(fontSize: 14, color: context.palette.onSurface),
                  icon: Icon(Icons.expand_more,
                      size: 20, color: context.palette.ink3),
                  decoration: const InputDecoration(isDense: true),
                  items: [
                    for (final a in accounts)
                      DropdownMenuItem(
                          value: '${a['id']}',
                          child:
                              Text('${a['name']} (${a['currency'] ?? 'TRY'})')),
                  ],
                  onChanged: (v) {
                    state.accountId = v;
                    onChanged();
                  },
                ),
        ),
        const SizedBox(height: 10),
        HanioField(
          label: 'Yöntem',
          child: Wrap(spacing: 8, runSpacing: 8, children: [
            for (final e in settleMethodLabels.entries)
              choicePill(context, e.value, state.method == e.key, () {
                state.method = e.key;
                onChanged();
              }),
          ]),
        ),
      ],
    ]);
  }
}

/// Tarih secim alani.
class DateField extends StatelessWidget {
  const DateField({super.key, required this.value, required this.onChanged});
  final DateTime value;
  final ValueChanged<DateTime> onChanged;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: () async {
        final d = await showDatePicker(
          context: context,
          initialDate: value,
          firstDate: DateTime(2020),
          // Ileri tarihli iade/degisim girilmez.
          lastDate: DateTime.now(),
        );
        if (d != null) onChanged(d);
      },
      child: InputDecorator(
        decoration: const InputDecoration(isDense: true),
        child: Row(children: [
          Expanded(
              child: Text(dayText(value),
                  style: TextStyle(fontSize: 14, color: p.onSurface))),
          Icon(Icons.calendar_today_outlined, size: 18, color: p.ink3),
        ]),
      ),
    );
  }
}
