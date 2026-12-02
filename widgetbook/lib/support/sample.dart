import 'package:material_ui/material_ui.dart';

/// Use case'lerin ortak sayfa iskeleti: uygulamadaki gibi yalniz
/// `Scaffold(body: ...)` (AppBar yok, zemin saydam) + kaydirilabilir govde.
class CatalogPage extends StatelessWidget {
  const CatalogPage({super.key, required this.children, this.note});

  final List<Widget> children;

  /// Use case'in ustunde kisa aciklama (katalogu okuyan gelistirici icin).
  final String? note;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (note != null) ...[
              CatalogNote(note!),
              const SizedBox(height: 12),
            ],
            for (var i = 0; i < children.length; i++) ...[
              children[i],
              if (i != children.length - 1) const SizedBox(height: 12),
            ],
          ],
        ),
      ),
    );
  }
}

/// Katalog aciklamasi (kucuk, ikon + metin).
class CatalogNote extends StatelessWidget {
  const CatalogNote(this.text, {super.key});
  final String text;

  @override
  Widget build(BuildContext context) {
    final style = Theme.of(context).textTheme.bodySmall;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(Icons.info_outline, size: 16, color: style?.color),
        const SizedBox(width: 6),
        Expanded(child: Text(text, style: style)),
      ],
    );
  }
}

/// Ornek musteri/tedarikci kayitlari (API'nin `/customers` bicimine yakin).
/// Iletisim bilgileri sahtedir: `.example` e-posta, atanmamis `0500` oneki.
const samplePartners = <Map<String, dynamic>>[
  {
    'id': 'p1',
    'name': 'Anadolu Dental Klinik',
    'city': 'Ankara',
    'phone': '0500 000 00 01',
  },
  {
    'id': 'p2',
    'name': 'Ege Medikal Ltd. Şti.',
    'city': 'İzmir',
    'phone': '0500 000 00 02',
  },
  {
    'id': 'p3',
    'name': 'Işık Ağız ve Diş Sağlığı Merkezi',
    'city': 'İstanbul',
    'phone': '0500 000 00 03',
  },
  {
    'id': 'p4',
    'name': 'Çukurova Hastane Sarf A.Ş.',
    'city': 'Adana',
    'phone': '',
  },
  {
    'id': 'p5',
    'name': 'Karadeniz İmplant Deposu',
    'city': 'Trabzon',
    'phone': '0500 000 00 05',
  },
];

/// Mevcut urun kategorileri (`/products/facets` yerine).
const sampleCategories = [
  'Dental implant',
  'Dental sarf',
  'İmplant üst yapı',
  'Hastane sarfı',
  'Cerrahi alet',
  'Cihaz',
  'Sterilizasyon',
];

/// Ornek tarih: 28.10.2026.
final sampleDate = DateTime(2026, 10, 28);
