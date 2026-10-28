/// Belge (teklif / satis-alis ozeti) PDF sablonu.
///
/// Sirkete ait `companies.document_layout` (jsonb) kolonundan gelir. Kolon
/// NULL ise [PdfTemplate.defaults] kullanilir; varsayilanlar eski sabit
/// tasarimin BIREBIR aynisidir, yani mevcut sirketler icin gorunum degismez.
///
/// Bu dosya bilerek saf Dart'tir: ne `package:flutter` ne `package:pdf`
/// import eder. Renkler hex string olarak tutulur; render eden taraf
/// [hexToArgb] ile kendi renk tipini uretir.
library;

/// '#0F766E' / '0F766E' / '#FF0F766E' -> 0xFF0F766E. Cozulemezse null.
int? hexToArgb(String? hex) {
  if (hex == null) return null;
  var h = hex.trim().replaceFirst('#', '');
  if (h.length == 6) h = 'FF$h';
  if (h.length != 8) return null;
  return int.tryParse(h, radix: 16);
}

/// 0xFF0F766E -> '#0F766E' (alfa atilir; sablonda saydamlik yok).
String argbToHex(int argb) =>
    '#${(argb & 0xFFFFFF).toRadixString(16).toUpperCase().padLeft(6, '0')}';

/// Belge tipleri. Siparis kaydindan turetilir (bkz. [DocKind.fromOrder]).
enum DocKind {
  draft('draft', 'TEKLİF', 'Teklif'),
  sales('sales', 'SATIŞ ÖZETİ', 'Satış Özeti'),
  purchase('purchase', 'ALIŞ ÖZETİ', 'Alış Özeti');

  const DocKind(this.key, this.defaultTitle, this.screenTitle);

  final String key;

  /// PDF'in sag ust kosesindeki buyuk baslik (kullanici degistirebilir).
  final String defaultTitle;

  /// Uygulama ici ekran basligi (sabit).
  final String screenTitle;

  static DocKind fromOrder({required bool isDraft, required bool isPurchase}) {
    if (isDraft) return DocKind.draft;
    return isPurchase ? DocKind.purchase : DocKind.sales;
  }

  static DocKind byKey(String key) => DocKind.values
      .firstWhere((e) => e.key == key, orElse: () => DocKind.sales);
}

/// Urun tablosunda gosterilebilecek kolonlar.
class ItemColumns {
  ItemColumns._();
  static const name = 'name';
  static const qty = 'qty';
  static const unitPrice = 'unit_price';
  static const discount = 'discount';
  static const vat = 'vat';
  static const total = 'total';

  /// Sunum sirasi sabittir; kullanici yalnizca ACAR/KAPATIR.
  static const all = <String>[name, qty, unitPrice, discount, vat, total];

  /// Urun adi belgeyi anlamsiz kilmamak icin kapatilamaz.
  static const mandatory = <String>{name};

  static const labels = <String, String>{
    name: 'ÜRÜN',
    qty: 'MİKTAR',
    unitPrice: 'BİRİM FİYAT',
    discount: 'İSKONTO',
    vat: 'KDV',
    total: 'TUTAR',
  };

  /// Editorde gosterilen kisa Turkce ad.
  static const shortLabels = <String, String>{
    name: 'Ürün adı',
    qty: 'Miktar',
    unitPrice: 'Birim fiyat',
    discount: 'İskonto',
    vat: 'KDV',
    total: 'Tutar',
  };

  static const flex = <String, double>{
    name: 3.6,
    qty: 1.3,
    unitPrice: 1.8,
    discount: 1.5,
    vat: 1.1,
    total: 2,
  };
}

/// Toplamlar bloguna girebilecek satirlar.
class TotalRows {
  TotalRows._();
  static const subtotal = 'subtotal';
  static const tax = 'tax';
  static const grand = 'grand';
  static const fx = 'fx';
  static const paid = 'paid';
  static const remaining = 'remaining';

  static const all = <String>[subtotal, tax, grand, fx, paid, remaining];

  /// Genel toplamsiz belge olmaz.
  static const mandatory = <String>{grand};

  static const labels = <String, String>{
    subtotal: 'Ara toplam',
    tax: 'KDV',
    grand: 'Genel Toplam',
    fx: 'TRY karşılığı',
    paid: 'Ödenen',
    remaining: 'Kalan',
  };
}

/// Belge bolumleri. Listedeki SIRA, PDF'teki sirayi belirler.
class SectionKeys {
  SectionKeys._();
  static const parties = 'parties';
  static const items = 'items';
  static const totals = 'totals';
  static const installments = 'installments';
  static const notes = 'notes';
  static const terms = 'terms';
  static const signature = 'signature';

  static const labels = <String, String>{
    parties: 'Taraflar',
    items: 'Ürün tablosu',
    totals: 'Toplamlar',
    installments: 'Ödeme takvimi',
    notes: 'Sipariş notu',
    terms: 'Şartlar / açıklama',
    signature: 'İmza alanı',
  };

  static const hints = <String, String>{
    parties: 'Müşteri/tedarikçi bilgisi ve sipariş durumu kutuları',
    items: 'Kalemler tablosu',
    totals: 'Ara toplam, KDV, genel toplam',
    installments: 'Taksit varsa vade tablosu',
    notes: 'Siparişteki not alanı',
    terms: 'Her belgede çıkacak sabit metin',
    signature: 'Altta iki imza kutusu',
  };
}

/// Logo konumu.
enum LogoPos {
  left('left', 'Solda'),
  right('right', 'Sağda'),
  none('none', 'Gizli');

  const LogoPos(this.key, this.label);
  final String key;
  final String label;

  static LogoPos byKey(String? key) => LogoPos.values
      .firstWhere((e) => e.key == key, orElse: () => LogoPos.left);
}

/// Kagit boyutu.
enum PaperSize {
  a4('a4', 'A4'),
  letter('letter', 'Letter');

  const PaperSize(this.key, this.label);
  final String key;
  final String label;

  static PaperSize byKey(String? key) => PaperSize.values
      .firstWhere((e) => e.key == key, orElse: () => PaperSize.a4);
}

/// Ust bilgi (antet) ayarlari.
class HeaderConfig {
  const HeaderConfig({
    this.logo = LogoPos.left,
    this.showLegalName = true,
    this.showTaxInfo = true,
    this.showAddress = true,
    this.showContact = true,
    this.showCode = true,
    this.showDate = true,
  });

  final LogoPos logo;
  final bool showLegalName;
  final bool showTaxInfo;
  final bool showAddress;
  final bool showContact;
  final bool showCode;
  final bool showDate;

  HeaderConfig copyWith({
    LogoPos? logo,
    bool? showLegalName,
    bool? showTaxInfo,
    bool? showAddress,
    bool? showContact,
    bool? showCode,
    bool? showDate,
  }) =>
      HeaderConfig(
        logo: logo ?? this.logo,
        showLegalName: showLegalName ?? this.showLegalName,
        showTaxInfo: showTaxInfo ?? this.showTaxInfo,
        showAddress: showAddress ?? this.showAddress,
        showContact: showContact ?? this.showContact,
        showCode: showCode ?? this.showCode,
        showDate: showDate ?? this.showDate,
      );

  factory HeaderConfig.fromJson(Map<String, dynamic> j) => HeaderConfig(
        logo: LogoPos.byKey(j['logo']?.toString()),
        showLegalName: _bool(j['showLegalName'], true),
        showTaxInfo: _bool(j['showTaxInfo'], true),
        showAddress: _bool(j['showAddress'], true),
        showContact: _bool(j['showContact'], true),
        showCode: _bool(j['showCode'], true),
        showDate: _bool(j['showDate'], true),
      );

  Map<String, dynamic> toJson() => {
        'logo': logo.key,
        'showLegalName': showLegalName,
        'showTaxInfo': showTaxInfo,
        'showAddress': showAddress,
        'showContact': showContact,
        'showCode': showCode,
        'showDate': showDate,
      };
}

/// Alt bilgi ayarlari.
class FooterConfig {
  const FooterConfig({this.text = '', this.showPageNumbers = false});

  /// Bos ise varsayilan metin ("Bu belge X tarafindan olusturulmustur.") basilir.
  final String text;
  final bool showPageNumbers;

  FooterConfig copyWith({String? text, bool? showPageNumbers}) => FooterConfig(
        text: text ?? this.text,
        showPageNumbers: showPageNumbers ?? this.showPageNumbers,
      );

  factory FooterConfig.fromJson(Map<String, dynamic> j) => FooterConfig(
        text: (j['text'] ?? '').toString(),
        showPageNumbers: _bool(j['showPageNumbers'], false),
      );

  Map<String, dynamic> toJson() =>
      {'text': text, 'showPageNumbers': showPageNumbers};
}

/// Tek bir bolumun ayari. [columns], [rows] ve [text] yalnizca ilgili
/// bolum icin anlamlidir; digerlerinde bos kalir.
class SectionConfig {
  const SectionConfig({
    required this.key,
    this.visible = true,
    this.columns = const <String>[],
    this.rows = const <String>[],
    this.text = '',
  });

  final String key;
  final bool visible;
  final List<String> columns;
  final List<String> rows;
  final String text;

  SectionConfig copyWith({
    bool? visible,
    List<String>? columns,
    List<String>? rows,
    String? text,
  }) =>
      SectionConfig(
        key: key,
        visible: visible ?? this.visible,
        columns: columns ?? this.columns,
        rows: rows ?? this.rows,
        text: text ?? this.text,
      );

  factory SectionConfig.fromJson(Map<String, dynamic> j) => SectionConfig(
        key: (j['key'] ?? '').toString(),
        visible: _bool(j['visible'], true),
        columns: _stringList(j['columns']),
        rows: _stringList(j['rows']),
        text: (j['text'] ?? '').toString(),
      );

  Map<String, dynamic> toJson() {
    final m = <String, dynamic>{'key': key, 'visible': visible};
    if (columns.isNotEmpty) m['columns'] = columns;
    if (rows.isNotEmpty) m['rows'] = rows;
    if (text.isNotEmpty) m['text'] = text;
    return m;
  }
}

/// Sirketin belge sablonu.
class PdfTemplate {
  const PdfTemplate({
    required this.accentHex,
    required this.paper,
    required this.header,
    required this.sections,
    required this.titles,
    required this.footer,
  });

  /// Marka rengi (baslik, cizgi, tablo basligi).
  final String accentHex;
  final PaperSize paper;
  final HeaderConfig header;

  /// Sira ONEMLI: PDF bolumleri bu sirayla basilir.
  final List<SectionConfig> sections;

  /// Belge tipi -> buyuk baslik. Eksik anahtarlar varsayilana duser.
  final Map<String, String> titles;
  final FooterConfig footer;

  /// Eski sabit tasarimin birebir karsiligi.
  static PdfTemplate defaults() => const PdfTemplate(
        accentHex: '#0F766E',
        paper: PaperSize.a4,
        header: HeaderConfig(),
        sections: [
          SectionConfig(key: SectionKeys.parties),
          SectionConfig(key: SectionKeys.items, columns: ItemColumns.all),
          SectionConfig(key: SectionKeys.totals, rows: TotalRows.all),
          SectionConfig(key: SectionKeys.installments),
          SectionConfig(key: SectionKeys.notes),
          SectionConfig(key: SectionKeys.terms, visible: false),
          SectionConfig(key: SectionKeys.signature, visible: false),
        ],
        titles: {},
        footer: FooterConfig(),
      );

  /// [json] null / bos / bozuksa varsayilan doner. Kismi JSON de kabul edilir:
  /// eksik anahtarlar varsayilandan tamamlanir, bilinmeyen bolumler atilir,
  /// eksik bolumler sona (gizli degil, varsayilan gorunurlukte) eklenir.
  factory PdfTemplate.fromJson(Map<String, dynamic>? json) {
    final d = defaults();
    if (json == null || json.isEmpty) return d;

    final rawSections = (json['sections'] as List?) ?? const [];
    final parsed = <String, SectionConfig>{};
    final order = <String>[];
    for (final raw in rawSections) {
      if (raw is! Map) continue;
      final sc = SectionConfig.fromJson(Map<String, dynamic>.from(raw));
      if (!SectionKeys.labels.containsKey(sc.key)) continue; // bilinmeyen bolum
      if (parsed.containsKey(sc.key)) continue; // tekrar
      parsed[sc.key] = sc;
      order.add(sc.key);
    }
    // JSON'da hic gecmeyen bolumleri varsayilan sirasiyla sona ekle.
    for (final def in d.sections) {
      if (!parsed.containsKey(def.key)) {
        parsed[def.key] = def;
        order.add(def.key);
      }
    }

    final sections = <SectionConfig>[];
    for (final key in order) {
      var sc = parsed[key]!;
      final def = d.sections.firstWhere((e) => e.key == key);
      // Kolon/satir listeleri bos geldiyse varsayilana dus; zorunlu olanlari
      // her durumda geri koy (kullanici JSON'u elle bozmus olabilir).
      if (key == SectionKeys.items) {
        var cols = sc.columns.where(ItemColumns.all.contains).toList();
        if (cols.isEmpty) cols = List<String>.from(def.columns);
        for (final r in ItemColumns.mandatory) {
          if (!cols.contains(r)) cols.insert(0, r);
        }
        cols.sort((a, b) =>
            ItemColumns.all.indexOf(a).compareTo(ItemColumns.all.indexOf(b)));
        sc = sc.copyWith(columns: cols);
      } else if (key == SectionKeys.totals) {
        var rows = sc.rows.where(TotalRows.all.contains).toList();
        if (rows.isEmpty) rows = List<String>.from(def.rows);
        for (final r in TotalRows.mandatory) {
          if (!rows.contains(r)) rows.add(r);
        }
        rows.sort((a, b) =>
            TotalRows.all.indexOf(a).compareTo(TotalRows.all.indexOf(b)));
        sc = sc.copyWith(rows: rows);
      }
      sections.add(sc);
    }

    final titles = <String, String>{};
    final rawTitles = json['titles'];
    if (rawTitles is Map) {
      rawTitles.forEach((k, v) {
        final key = k.toString();
        final val = (v ?? '').toString().trim();
        if (val.isNotEmpty && DocKind.values.any((e) => e.key == key)) {
          titles[key] = val;
        }
      });
    }

    final rawAccent = json['accent'];
    final accentHex = (rawAccent is String && hexToArgb(rawAccent) != null)
        ? rawAccent
        : d.accentHex;

    return PdfTemplate(
      accentHex: accentHex,
      paper: PaperSize.byKey(json['paper']?.toString()),
      header: json['header'] is Map
          ? HeaderConfig.fromJson(
              Map<String, dynamic>.from(json['header'] as Map))
          : d.header,
      sections: sections,
      titles: titles,
      footer: json['footer'] is Map
          ? FooterConfig.fromJson(
              Map<String, dynamic>.from(json['footer'] as Map))
          : d.footer,
    );
  }

  Map<String, dynamic> toJson() => {
        'accent': accentHex,
        'paper': paper.key,
        'header': header.toJson(),
        'sections': sections.map((e) => e.toJson()).toList(),
        'titles': titles,
        'footer': footer.toJson(),
      };

  PdfTemplate copyWith({
    String? accentHex,
    PaperSize? paper,
    HeaderConfig? header,
    List<SectionConfig>? sections,
    Map<String, String>? titles,
    FooterConfig? footer,
  }) =>
      PdfTemplate(
        accentHex: accentHex ?? this.accentHex,
        paper: paper ?? this.paper,
        header: header ?? this.header,
        sections: sections ?? this.sections,
        titles: titles ?? this.titles,
        footer: footer ?? this.footer,
      );

  /// Marka rengi ARGB olarak (cozulemezse varsayilan teal).
  int get accentArgb => hexToArgb(accentHex) ?? 0xFF0F766E;

  SectionConfig section(String key) => sections.firstWhere(
        (e) => e.key == key,
        orElse: () => SectionConfig(key: key, visible: false),
      );

  bool isVisible(String key) => section(key).visible;

  /// Belge tipi icin buyuk baslik.
  String titleFor(DocKind kind) {
    final t = titles[kind.key];
    return (t == null || t.trim().isEmpty) ? kind.defaultTitle : t.trim();
  }

  /// Tek bir bolumun yerini degistirir (editorde yukari/asagi).
  PdfTemplate movedSection(int from, int to) {
    if (from < 0 || from >= sections.length) return this;
    if (to < 0 || to >= sections.length) return this;
    final list = List<SectionConfig>.from(sections);
    final item = list.removeAt(from);
    list.insert(to, item);
    return copyWith(sections: list);
  }

  /// Tek bir bolumu gunceller.
  PdfTemplate withSection(SectionConfig updated) => copyWith(
        sections:
            sections.map((e) => e.key == updated.key ? updated : e).toList(),
      );
}

bool _bool(dynamic v, bool fallback) {
  if (v is bool) return v;
  if (v is num) return v != 0;
  if (v is String) {
    final s = v.toLowerCase().trim();
    if (s == 'true' || s == '1') return true;
    if (s == 'false' || s == '0') return false;
  }
  return fallback;
}

List<String> _stringList(dynamic v) {
  if (v is! List) return const <String>[];
  return v.map((e) => (e ?? '').toString()).where((e) => e.isNotEmpty).toList();
}
