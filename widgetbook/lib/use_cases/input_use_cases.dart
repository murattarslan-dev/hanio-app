import 'package:material_ui/material_ui.dart';
import 'package:hanio_app/core/theme/app_theme.dart';
import 'package:hanio_app/core/utils/format.dart';
import 'package:hanio_app/core/widgets/barcode_scanner.dart';
import 'package:hanio_app/core/widgets/category_field.dart';
import 'package:hanio_app/core/widgets/hanio_ui.dart';
import 'package:hanio_app/core/widgets/partner_picker.dart';
import 'package:hanio_app/core/widgets/signature_pad.dart';
import 'package:hanio_app/core/widgets/vat_mode.dart';
import 'package:widgetbook/widgetbook.dart';

import '../support/sample.dart';

/// Girdi bilesenleri: KDV modu, kategori, partner secici, imza, barkod.
List<WidgetbookNode> inputComponents() => [
  WidgetbookComponent(
    name: 'VatModeToggle / VatHint',
    useCases: [
      WidgetbookUseCase(
        name: 'Fiyat girişi',
        builder: (context) => CatalogPage(
          note:
              'Sunucu KDV hariç saklar; KDV dahil girilen tutar '
              'vatExclusive ile hariçe çevrilir.',
          children: [
            _VatDemo(
              rate: context.knobs.double.input(
                label: 'KDV oranı (%)',
                initialValue: 20,
              ),
            ),
          ],
        ),
      ),
    ],
  ),
  WidgetbookComponent(
    name: 'CategoryField',
    useCases: [
      WidgetbookUseCase(
        name: 'Otomatik tamamlama',
        builder: (context) => const CatalogPage(
          note:
              'Örn. "i" ya da "imp" yaz: Türkçe I/İ duyarsız, önce '
              'başlayanlar. Listede olmayan kategori de yazılabilir.',
          children: [_CategoryDemo()],
        ),
      ),
    ],
  ),
  WidgetbookComponent(
    name: 'PartnerPickerField',
    useCases: [
      WidgetbookUseCase(
        name: 'Aramalı seçici',
        builder: (context) => CatalogPage(
          note:
              'Sunucu araması yerine yerel örnek liste (300 ms gecikme). '
              'Alt panel kök navigator\'da açılır.',
          children: [
            _PartnerDemo(
              fail: context.knobs.boolean(
                label: 'Arama hatası',
                initialValue: false,
              ),
            ),
          ],
        ),
      ),
    ],
  ),
  WidgetbookComponent(
    name: 'SignaturePad',
    useCases: [
      WidgetbookUseCase(
        name: 'İmza alanı',
        builder: (context) => CatalogPage(
          children: [
            _SignatureDemo(
              height: context.knobs.double.input(
                label: 'Yükseklik',
                initialValue: 190,
              ),
            ),
          ],
        ),
      ),
      WidgetbookUseCase(
        name: 'İmza paneli',
        builder: (context) => const CatalogPage(
          note: 'showSignaturePadSheet: kök navigator\'da alt panel.',
          children: [_SignatureSheetDemo()],
        ),
      ),
    ],
  ),
  WidgetbookComponent(
    name: 'Barkod tarayıcı',
    useCases: [
      WidgetbookUseCase(
        name: 'Tekli / sürekli',
        builder: (context) => CatalogPage(
          note:
              'Tarayıcı kamera kullanır; katalogda yalnız tetikleyici '
              'düğmeler gösterilir. Gerçek tarayıcıyı denemek için '
              '"Kamerayı aç" knob\'unu aç (tarayıcı kamera izni ister).',
          children: [
            _ScannerDemo(
              live: context.knobs.boolean(
                label: 'Kamerayı aç',
                initialValue: false,
              ),
            ),
          ],
        ),
      ),
    ],
  ),
];

class _VatDemo extends StatefulWidget {
  const _VatDemo({required this.rate});
  final double rate;

  @override
  State<_VatDemo> createState() => _VatDemoState();
}

class _VatDemoState extends State<_VatDemo> {
  VatMode _mode = VatMode.excl;
  final _price = TextEditingController(text: '1.250');

  @override
  void dispose() {
    _price.dispose();
    super.dispose();
  }

  double get _amount => parseNum(_price.text) ?? 0;

  void _switch(VatMode m) {
    // Ayni fiyati korumak icin girilen tutar yeni moda cevrilir (cagiranin isi).
    final converted = m == VatMode.incl
        ? vatInclusive(_amount, widget.rate)
        : vatExclusive(_amount, widget.rate);
    setState(() {
      _mode = m;
      _price.text = numToInput(converted);
    });
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        VatModeToggle(mode: _mode, onChanged: _switch),
        const SizedBox(height: 12),
        HanioField(
          label: 'Birim fiyat (TRY)',
          child: TextField(
            controller: _price,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            textInputAction: TextInputAction.done,
            inputFormatters: [ThousandsInputFormatter()],
            onChanged: (_) => setState(() {}),
          ),
        ),
        const SizedBox(height: 6),
        VatHint(
          mode: _mode,
          amount: _amount,
          ratePct: widget.rate,
          currency: 'TRY',
        ),
      ],
    );
  }
}

class _CategoryDemo extends StatefulWidget {
  const _CategoryDemo();

  @override
  State<_CategoryDemo> createState() => _CategoryDemoState();
}

class _CategoryDemoState extends State<_CategoryDemo> {
  final _c = TextEditingController();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        HanioField(
          label: 'Kategori',
          child: CategoryField(
            controller: _c,
            categories: sampleCategories,
            textInputAction: TextInputAction.done,
            decoration: const InputDecoration(hintText: 'Örn. Dental implant'),
          ),
        ),
        const SizedBox(height: 180),
      ],
    );
  }
}

class _PartnerDemo extends StatefulWidget {
  const _PartnerDemo({required this.fail});
  final bool fail;

  @override
  State<_PartnerDemo> createState() => _PartnerDemoState();
}

class _PartnerDemoState extends State<_PartnerDemo> {
  String? _name;

  Future<List<Map<String, dynamic>>> _search(String q) async {
    await Future<void>.delayed(const Duration(milliseconds: 300));
    if (widget.fail) throw Exception('Arama başarısız');
    final t = q.trim().toLowerCase();
    return samplePartners
        .where((p) => '${p['name']}'.toLowerCase().contains(t))
        .toList();
  }

  @override
  Widget build(BuildContext context) {
    return HanioField(
      label: 'Müşteri',
      child: PartnerPickerField(
        name: _name,
        search: _search,
        onPicked: (m) => setState(() => _name = '${m['name']}'),
      ),
    );
  }
}

class _SignatureDemo extends StatefulWidget {
  const _SignatureDemo({required this.height});
  final double height;

  @override
  State<_SignatureDemo> createState() => _SignatureDemoState();
}

class _SignatureDemoState extends State<_SignatureDemo> {
  final _c = SignaturePadController();
  String _info = 'Henüz PNG üretilmedi.';

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  Future<void> _export() async {
    final url = await _c.toPngDataUrl();
    if (!mounted) return;
    setState(
      () => _info = url == null
          ? 'İmza boş: önce çizin.'
          : 'PNG data URL üretildi (${qty(url.length)} karakter).',
    );
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SignaturePad(
          controller: _c,
          height: widget.height < 80 ? 80 : widget.height,
        ),
        const SizedBox(height: 10),
        Wrap(
          spacing: 10,
          runSpacing: 10,
          children: [
            HanioButton(
              'Temizle',
              icon: Icons.backspace_outlined,
              tone: HanioTone.neutral,
              onPressed: _c.clear,
            ),
            HanioButton(
              'PNG üret',
              icon: Icons.image_outlined,
              onPressed: _export,
            ),
          ],
        ),
        const SizedBox(height: 8),
        Text(_info, style: TextStyle(color: context.palette.ink2)),
      ],
    );
  }
}

class _SignatureSheetDemo extends StatefulWidget {
  const _SignatureSheetDemo();

  @override
  State<_SignatureSheetDemo> createState() => _SignatureSheetDemoState();
}

class _SignatureSheetDemoState extends State<_SignatureSheetDemo> {
  String _info = 'Henüz imza alınmadı.';

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        HanioButton(
          'İmza al',
          icon: Icons.draw_outlined,
          onPressed: () async {
            final url = await showSignaturePadSheet(context);
            if (!mounted) return;
            setState(
              () => _info = url == null
                  ? 'Vazgeçildi.'
                  : 'İmza alındı (${qty(url.length)} karakter).',
            );
          },
        ),
        const SizedBox(height: 10),
        Text(_info),
      ],
    );
  }
}

class _ScannerDemo extends StatefulWidget {
  const _ScannerDemo({required this.live});
  final bool live;

  @override
  State<_ScannerDemo> createState() => _ScannerDemoState();
}

class _ScannerDemoState extends State<_ScannerDemo> {
  String _info = 'Henüz okutulmadı.';

  void _note() => ScaffoldMessenger.maybeOf(
    context,
  )?.showSnackBar(const SnackBar(content: Text('Kamera katalogda kapalı.')));

  Future<void> _single() async {
    if (!widget.live) return _note();
    final code = await showBarcodeScanner(context);
    if (mounted) setState(() => _info = code ?? 'Vazgeçildi.');
  }

  Future<void> _continuous() async {
    if (!widget.live) return _note();
    final codes = <String>[];
    final n = await showContinuousScanner(
      context,
      title: 'Kalemleri okut',
      onCode: (code) async {
        codes.add(code);
        return null;
      },
    );
    if (mounted) setState(() => _info = '$n kod okundu: ${codes.join(', ')}');
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: 10,
          runSpacing: 10,
          children: [
            HanioButton(
              'Barkod okut',
              icon: Icons.qr_code_scanner,
              onPressed: _single,
            ),
            HanioButton(
              'Sürekli okut',
              icon: Icons.playlist_add,
              tone: HanioTone.neutral,
              onPressed: _continuous,
            ),
          ],
        ),
        const SizedBox(height: 10),
        Text(_info),
      ],
    );
  }
}
