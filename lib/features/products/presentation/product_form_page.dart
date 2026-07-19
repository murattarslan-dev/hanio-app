import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';

import '../../../core/network/api_error.dart';
import '../../../core/responsive/responsive_layout.dart' show isWide;
import '../../../core/utils/format.dart';
import '../data/product_repository.dart';

const _brand = Color(0xFF0F6E56);

class ProductFormPage extends StatefulWidget {
  const ProductFormPage({super.key, this.id});
  final String? id;

  @override
  State<ProductFormPage> createState() => _ProductFormPageState();
}

class _ProductFormPageState extends State<ProductFormPage> {
  final _repo = ProductRepository();
  final _formKey = GlobalKey<FormState>();
  final _c = <String, TextEditingController>{};
  String _currency = 'TRY';
  String _costCurrency = 'TRY';
  bool _isActive = true;
  bool _isFeatured = false;
  String? _image;
  bool _loading = true, _saving = false, _uploading = false;

  static const _keys = ['name', 'sku', 'barcode', 'code', 'brand', 'category', 'unit', 'price', 'cost', 'tax_rate', 'discount_rate', 'description'];
  static const _money = {'price', 'cost'};

  @override
  void initState() {
    super.initState();
    for (final k in _keys) {
      _c[k] = TextEditingController();
    }
    if (widget.id == null) {
      _c['unit']!.text = 'adet';
      _loading = false;
    } else {
      _load();
    }
  }

  Future<void> _load() async {
    try {
      final m = await _repo.detail(widget.id!);
      if (!mounted) return;
      for (final k in _keys) {
        _c[k]!.text = _money.contains(k) ? numToInput(m[k]) : (m[k]?.toString() ?? '');
      }
      _currency = (m['currency'] ?? 'TRY').toString();
      _costCurrency = (m['cost_currency'] ?? 'TRY').toString();
      _isActive = m['is_active'] != false;
      _isFeatured = m['is_featured'] == true;
      _image = (m['image_url'] ?? '').toString();
      setState(() => _loading = false);
    } catch (_) {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  void dispose() {
    for (final c in _c.values) {
      c.dispose();
    }
    super.dispose();
  }

  void _snack(String m) => ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(m)));

  Future<void> _pickImage() async {
    final f = await ImagePicker().pickImage(source: ImageSource.gallery, imageQuality: 82);
    if (f == null) return;
    setState(() => _uploading = true);
    try {
      final url = await _repo.uploadImage(f);
      if (mounted) setState(() => _image = url);
    } catch (e) {
      if (mounted) _snack(apiErrorMessage(e));
    } finally {
      if (mounted) setState(() => _uploading = false);
    }
  }

  double _num(String s) => double.tryParse(unformatInput(s)) ?? 0;

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    final body = <String, dynamic>{
      'name': _c['name']!.text.trim(),
      'currency': _currency,
      'cost_currency': _costCurrency,
      'is_active': _isActive,
      'is_featured': _isFeatured,
      if ((_image ?? '').isNotEmpty) 'image_url': _image,
    };
    for (final k in _keys) {
      if (k == 'name') continue;
      final t = _c[k]!.text.trim();
      if (t.isEmpty) continue;
      body[k] = (_money.contains(k) || k == 'tax_rate' || k == 'discount_rate') ? _num(t) : t;
    }
    setState(() => _saving = true);
    try {
      if (widget.id == null) {
        await _repo.create(body);
      } else {
        await _repo.update(widget.id!, body);
      }
      if (!mounted) return;
      _snack(widget.id == null ? 'Ürün eklendi' : 'Güncellendi');
      context.go(widget.id == null ? '/m/products' : '/m/products/${widget.id}');
    } catch (e) {
      if (mounted) {
        setState(() => _saving = false);
        _snack(apiErrorMessage(e));
      }
    }
  }

  void _close() => context.go(widget.id == null ? '/m/products' : '/m/products/${widget.id}');

  @override
  Widget build(BuildContext context) {
    final title = widget.id == null ? 'Yeni ürün' : 'Ürünü düzenle';
    if (_loading) {
      return isWide(context)
          ? const Center(child: CircularProgressIndicator())
          : Scaffold(appBar: AppBar(title: Text(title)), body: const Center(child: CircularProgressIndicator()));
    }
    final content = Column(children: [Expanded(child: _body()), _footer(context)]);
    if (isWide(context)) {
      final scheme = Theme.of(context).colorScheme;
      return Column(children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
          decoration: BoxDecoration(color: scheme.surface, border: Border(bottom: BorderSide(color: scheme.outlineVariant))),
          child: Row(children: [IconButton(icon: const Icon(Icons.arrow_back), onPressed: _close), const SizedBox(width: 4), Text(title, style: Theme.of(context).textTheme.titleLarge)]),
        ),
        Expanded(child: content),
      ]);
    }
    return Scaffold(appBar: AppBar(title: Text(title), leading: IconButton(icon: const Icon(Icons.close), onPressed: _close)), body: content);
  }

  Widget _body() {
    return Form(
      key: _formKey,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 20),
        children: [
          Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 820),
              child: Column(children: [
                _imagePicker(),
                const SizedBox(height: 14),
                _section(Icons.inventory_2_outlined, 'Kimlik', [
                  _field('name', 'Ad', required: true),
                  _two(_field('sku', 'SKU'), _field('barcode', 'Barkod')),
                  _field('code', 'Kod'),
                ]),
                _section(Icons.sell_outlined, 'Sınıflandırma', [
                  _two(_field('brand', 'Marka'), _field('category', 'Kategori')),
                  _field('unit', 'Birim'),
                ]),
                _section(Icons.payments_outlined, 'Fiyatlandırma', [
                  _two(_moneyField('price', 'Satış fiyatı'), _currencySel('Satış dövizi', _currency, (v) => setState(() => _currency = v))),
                  _two(_moneyField('cost', 'Alış fiyatı'), _currencySel('Alış dövizi', _costCurrency, (v) => setState(() => _costCurrency = v))),
                  _two(_field('tax_rate', 'KDV (%)', kb: const TextInputType.numberWithOptions(decimal: true)), _field('discount_rate', 'İskonto (%)', kb: const TextInputType.numberWithOptions(decimal: true))),
                ]),
                _section(Icons.tune, 'Durum', [
                  _toggle('Aktif', _isActive, (v) => setState(() => _isActive = v)),
                  _toggle('Öne çıkan', _isFeatured, (v) => setState(() => _isFeatured = v)),
                ]),
                _section(Icons.notes_outlined, 'Açıklama', [
                  _field('description', 'Açıklama', lines: 4),
                ]),
              ]),
            ),
          ),
        ],
      ),
    );
  }

  Widget _footer(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      decoration: BoxDecoration(color: scheme.surface, border: Border(top: BorderSide(color: scheme.outlineVariant))),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(children: [
            OutlinedButton(onPressed: _saving ? null : _close, child: const Text('Vazgeç')),
            const Spacer(),
            FilledButton(onPressed: _saving ? null : _save, child: _saving ? const SizedBox(height: 20, width: 20, child: CircularProgressIndicator(strokeWidth: 2)) : const Text('Kaydet')),
          ]),
        ),
      ),
    );
  }

  Widget _imagePicker() {
    final scheme = Theme.of(context).colorScheme;
    final url = _image ?? '';
    return Column(children: [
      Container(
        width: 120, height: 120, clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(color: scheme.surfaceContainerHighest, borderRadius: BorderRadius.circular(18)),
        child: _uploading
            ? const Center(child: CircularProgressIndicator())
            : (url.isEmpty
                ? Icon(Icons.inventory_2_outlined, size: 44, color: scheme.outline)
                : Image.network(url, fit: BoxFit.cover, errorBuilder: (_, __, ___) => Icon(Icons.broken_image_outlined, color: scheme.outline))),
      ),
      TextButton.icon(onPressed: _uploading ? null : _pickImage, icon: const Icon(Icons.add_a_photo_outlined, size: 18), label: Text(url.isEmpty ? 'Görsel ekle' : 'Değiştir')),
    ]);
  }

  Widget _section(IconData icon, String title, List<Widget> children) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(color: scheme.surface, borderRadius: BorderRadius.circular(16), border: Border.all(color: scheme.outlineVariant)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Container(width: 30, height: 30, decoration: BoxDecoration(color: const Color(0xFFE8F4EF), borderRadius: BorderRadius.circular(9)), child: Icon(icon, size: 17, color: _brand)),
          const SizedBox(width: 9),
          Text(title, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5)),
        ]),
        const SizedBox(height: 14),
        ...children,
      ]),
    );
  }

  Widget _field(String key, String label, {bool required = false, int lines = 1, TextInputType? kb}) => Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: TextFormField(
          controller: _c[key],
          keyboardType: lines > 1 ? TextInputType.multiline : kb,
          maxLines: lines,
          decoration: InputDecoration(labelText: label + (required ? ' *' : ''), border: const OutlineInputBorder()),
          validator: (v) => (required && (v == null || v.trim().isEmpty)) ? 'Zorunlu' : null,
        ),
      );

  Widget _moneyField(String key, String label) => Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: TextFormField(
          controller: _c[key],
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          inputFormatters: [ThousandsInputFormatter()],
          decoration: InputDecoration(labelText: label, border: const OutlineInputBorder()),
        ),
      );

  Widget _currencySel(String label, String value, ValueChanged<String> onChanged) => Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: DropdownButtonFormField<String>(
          value: value,
          decoration: InputDecoration(labelText: label, border: const OutlineInputBorder()),
          items: const [
            DropdownMenuItem(value: 'TRY', child: Text('TRY')),
            DropdownMenuItem(value: 'USD', child: Text('USD')),
            DropdownMenuItem(value: 'EUR', child: Text('EUR')),
          ],
          onChanged: (v) => onChanged(v ?? 'TRY'),
        ),
      );

  Widget _two(Widget a, Widget b) => Row(crossAxisAlignment: CrossAxisAlignment.start, children: [Expanded(child: a), const SizedBox(width: 12), Expanded(child: b)]);

  Widget _toggle(String label, bool value, ValueChanged<bool> onChanged) => SwitchListTile(contentPadding: EdgeInsets.zero, dense: true, title: Text(label), value: value, onChanged: onChanged);
}
