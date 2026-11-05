import 'package:flutter/material.dart';

import '../core/utils/format.dart';
import '../features/crud/model/field_def.dart';
import '../features/crud/model/module_config.dart';
import '../features/leads/logic/lead_rules.dart';
import '../features/tasks/data/task.dart'
    show taskPriorityLabels, taskStatusLabels;
import '../features/visits/logic/visit_rules.dart' show visitTypeLabels;

String _s(dynamic v) => v?.toString() ?? '';

/// Kayittaki para birimi; yoksa TRY.
String _cur(Map<String, dynamic> m, [String key = 'currency']) =>
    _s(m[key]).isEmpty ? 'TRY' : _s(m[key]);

/// Bos parcalari atarak " · " ile birlestirir.
String _join(List<String> parts) =>
    parts.where((e) => e.trim().isNotEmpty).join('  ·  ');

const _paymentStatusLabels = {
  'unpaid': 'Ödenmedi',
  'partial': 'Kısmi ödendi',
  'paid': 'Ödendi',
};
const _paymentMethodLabels = {
  'cash': 'Nakit',
  'credit_card': 'Kredi kartı',
  'eft': 'EFT / Havale',
  'check': 'Çek',
  'promissory_note': 'Senet',
};
const _paymentRecordStatus = {
  'cleared': 'Tamamlandı',
  'pending': 'Bekliyor',
  'bounced': 'Karşılıksız',
  'cancelled': 'İptal edildi',
  'draft': 'Taslak',
};

/// Tum moduller. Home kartlari, sidebar ve CRUD ekranlari bunu kullanir.
final List<ModuleConfig> kModuleConfigs = [
  ModuleConfig(
    key: 'customers',
    path: 'customers',
    title: 'Partnerler',
    icon: Icons.handshake_outlined,
    color: const Color(0xFF0F766E),
    itemTitle: (m) => _s(m['name']),
    itemSubtitle: (m) {
      final roles = [
        if (m['is_customer'] == true) 'Müşteri',
        if (m['is_supplier'] == true) 'Tedarikçi',
      ].join('/');
      final b = 'Bakiye: ${money(m['current_balance'], currency: 'TRY')}';
      return roles.isEmpty ? b : '$roles  ·  $b';
    },
    fields: const [
      FieldDef('name', 'Ad / Unvan', required: true),
      FieldDef('code', 'Kod'),
      FieldDef('type', 'Tip',
          type: FieldType.select,
          options: ['bireysel', 'kurumsal'],
          optionLabels: {'bireysel': 'Bireysel', 'kurumsal': 'Kurumsal'}),
      FieldDef('is_customer', 'Müşteri',
          type: FieldType.toggle, defaultBool: true),
      FieldDef('is_supplier', 'Tedarikçi', type: FieldType.toggle),
      FieldDef('segment', 'Segment'),
      FieldDef('category', 'Kategori'),
      FieldDef('first_name', 'Ad'),
      FieldDef('last_name', 'Soyad'),
      FieldDef('company_name', 'Firma Adı'),
      FieldDef('phone', 'Telefon', type: FieldType.phone),
      FieldDef('phone2', 'Telefon 2', type: FieldType.phone),
      FieldDef('whatsapp', 'WhatsApp', type: FieldType.phone),
      FieldDef('email', 'E-posta', type: FieldType.email),
      FieldDef('website', 'Web Sitesi'),
      FieldDef('tax_number', 'Vergi No'),
      FieldDef('tax_office', 'Vergi Dairesi'),
      FieldDef('national_id', 'TC Kimlik No'),
      FieldDef('birth_date', 'Doğum Tarihi', type: FieldType.date),
      FieldDef('gender', 'Cinsiyet',
          type: FieldType.select,
          options: ['erkek', 'kadin', 'diger'],
          optionLabels: {'erkek': 'Erkek', 'kadin': 'Kadın', 'diger': 'Diğer'}),
      FieldDef('source', 'Kaynak'),
      FieldDef('status', 'Durum', type: FieldType.select, options: [
        'active',
        'passive',
        'potential'
      ], optionLabels: {
        'active': 'Aktif',
        'passive': 'Pasif',
        'potential': 'Potansiyel'
      }),
      FieldDef('rating', 'Puan (1-5)', type: FieldType.number, max: 5),
      FieldDef('address', 'Adres', type: FieldType.multiline),
      FieldDef('city', 'Şehir'),
      FieldDef('district', 'İlçe'),
      FieldDef('postal_code', 'Posta Kodu'),
      FieldDef('location', 'Konum', type: FieldType.location),
      FieldDef('credit_limit', 'Kredi Limiti', type: FieldType.number),
      FieldDef('payment_term_days', 'Vade (gün)', type: FieldType.number),
      FieldDef('notes', 'Not', type: FieldType.multiline),
    ],
  ),
  ModuleConfig(
    key: 'leads',
    path: 'leads',
    title: 'Adaylar',
    icon: Icons.person_add_alt_1_outlined,
    color: const Color(0xFF2563EB),
    itemTitle: (m) => _s(m['name']),
    itemSubtitle: (m) => _join([
      leadStatusLabels[_s(m['status'])] ?? _s(m['status']),
      leadValueText(m) ?? '',
    ]),
    fields: const [
      FieldDef('name', 'Ad / Unvan', required: true, group: 'İletişim'),
      FieldDef('code', 'Kod', group: 'İletişim'),
      FieldDef('first_name', 'Ad', group: 'İletişim', half: true),
      FieldDef('last_name', 'Soyad', group: 'İletişim', half: true),
      FieldDef('company_name', 'Firma Adı', group: 'İletişim'),
      FieldDef('phone', 'Telefon',
          type: FieldType.phone, group: 'İletişim', half: true),
      FieldDef('phone2', 'Telefon 2',
          type: FieldType.phone, group: 'İletişim', half: true),
      FieldDef('whatsapp', 'WhatsApp',
          type: FieldType.phone, group: 'İletişim', half: true),
      FieldDef('email', 'E-posta',
          type: FieldType.email, group: 'İletişim', half: true),
      FieldDef('status', 'Durum',
          type: FieldType.select,
          options: ['new', 'contacted', 'qualified', 'proposal', 'won', 'lost'],
          optionLabels: leadStatusLabels,
          group: 'Fırsat'),
      FieldDef('estimated_value', 'Tahmini Değer',
          type: FieldType.number, group: 'Fırsat', half: true),
      FieldDef('currency', 'Döviz',
          type: FieldType.select,
          options: ['TRY', 'USD', 'EUR'],
          group: 'Fırsat',
          half: true),
      FieldDef('probability', 'Olasılık (%)',
          type: FieldType.number, group: 'Fırsat', half: true, max: 100),
      FieldDef('expected_close_date', 'Tahmini Kapanış',
          type: FieldType.date, group: 'Fırsat', half: true),
      FieldDef('source', 'Kaynak', group: 'Fırsat', half: true),
      FieldDef('medium', 'Mecra', group: 'Fırsat', half: true),
      FieldDef('campaign', 'Kampanya', group: 'Fırsat'),
      FieldDef('address', 'Adres', type: FieldType.multiline, group: 'Adres'),
      FieldDef('city', 'Şehir', group: 'Adres', half: true),
      FieldDef('district', 'İlçe', group: 'Adres', half: true),
      FieldDef('location', 'Konum', type: FieldType.location, group: 'Adres'),
      FieldDef('lost_reason', 'Kayıp Nedeni', group: 'Diğer'),
      FieldDef('notes', 'Not', type: FieldType.multiline, group: 'Diğer'),
    ],
  ),
  ModuleConfig(
    key: 'visits',
    path: 'visits',
    title: 'Ziyaretler',
    icon: Icons.location_on_outlined,
    color: const Color(0xFFEA580C),
    itemTitle: (m) => _s(m['purpose']).isEmpty ? 'Ziyaret' : _s(m['purpose']),
    itemSubtitle: (m) => _join([
      visitTypeLabels[_s(m['type'])] ?? _s(m['type']),
      _s(m['outcome']),
    ]),
    fields: const [
      FieldDef('type', 'Tip',
          type: FieldType.select,
          options: ['planned', 'unplanned'],
          optionLabels: {'planned': 'Planlı', 'unplanned': 'Plansız'}),
      FieldDef('purpose', 'Amaç'),
      FieldDef('outcome', 'Sonuç'),
      FieldDef('next_action', 'Sonraki adım'),
      FieldDef('notes', 'Not', type: FieldType.multiline),
    ],
  ),
  ModuleConfig(
    key: 'products',
    path: 'products',
    title: 'Ürünler',
    icon: Icons.inventory_2_outlined,
    color: const Color(0xFF7C3AED),
    itemTitle: (m) => _s(m['name']),
    itemSubtitle: (m) =>
        _join([_s(m['sku']), money(m['price'], currency: _cur(m))]),
    fields: const [
      FieldDef('name', 'Ad', required: true),
      FieldDef('sku', 'SKU'),
      FieldDef('brand', 'Marka'),
      FieldDef('category', 'Kategori'),
      FieldDef('price', 'Satış Fiyatı', type: FieldType.number),
      FieldDef('currency', 'Satış Dövizi',
          type: FieldType.select, options: ['TRY', 'USD', 'EUR']),
      FieldDef('cost', 'Alış Fiyatı', type: FieldType.number),
      FieldDef('cost_currency', 'Alış Dövizi',
          type: FieldType.select, options: ['TRY', 'USD', 'EUR']),
      FieldDef('unit', 'Birim'),
      FieldDef('tax_rate', 'KDV (%)', type: FieldType.number, max: 100),
      FieldDef('description', 'Açıklama', type: FieldType.multiline),
    ],
  ),
  // Urun paketleri: ozel modul (features/bundles); burada yalniz menu/baslik.
  ModuleConfig(
    key: 'bundles',
    path: 'bundles',
    title: 'Paketler',
    icon: Icons.widgets_outlined,
    color: const Color(0xFFD97706),
    itemTitle: (m) => _s(m['name']),
    itemSubtitle: (m) => money(m['price'], currency: _cur(m)),
  ),
  // Seri / lot (UTS) takibi: ozel modul (features/entitlements); burada yalniz menu/baslik.
  ModuleConfig(
    key: 'serials',
    path: 'serials',
    title: 'Seri / Lot Takibi',
    icon: Icons.qr_code_2,
    color: const Color(0xFF7C3AED),
    itemTitle: (m) => _s(m['serial_no'] ?? m['lot_no']),
    itemSubtitle: (m) => _s(m['customer_name']),
  ),
  ModuleConfig(
    key: 'warehouses',
    path: 'warehouses',
    title: 'Depolar',
    icon: Icons.warehouse_outlined,
    color: const Color(0xFF0891B2),
    itemTitle: (m) => _s(m['name']),
    itemSubtitle: (m) => _join([
      const {
            'main': 'Ana depo',
            'vehicle': 'Araç',
            'store': 'Mağaza'
          }[_s(m['type'])] ??
          _s(m['type']),
      _s(m['city']),
    ]),
    fields: const [
      FieldDef('name', 'Ad', required: true, group: 'Depo'),
      FieldDef('type', 'Tip',
          type: FieldType.select,
          options: ['main', 'vehicle', 'store'],
          optionLabels: {
            'main': 'Ana depo',
            'vehicle': 'Araç',
            'store': 'Mağaza'
          },
          group: 'Depo',
          half: true),
      FieldDef('vehicle_plate', 'Araç Plakası', group: 'Depo', half: true),
      FieldDef('city', 'Şehir', group: 'İletişim', half: true),
      FieldDef('phone', 'Telefon',
          type: FieldType.phone, group: 'İletişim', half: true),
      FieldDef('address', 'Adres',
          type: FieldType.multiline, group: 'İletişim'),
    ],
  ),
  ModuleConfig(
    key: 'orders',
    path: 'orders',
    title: 'Siparişler',
    icon: Icons.receipt_long_outlined,
    color: const Color(0xFF059669),
    canWrite: false, // olusturma kalem secimi gerektirir (sonraki faz)
    itemTitle: (m) => _s(m['code']).isEmpty ? 'Sipariş' : _s(m['code']),
    itemSubtitle: (m) => _join([
      money(m['grand_total'], currency: _cur(m)),
      _paymentStatusLabels[_s(m['payment_status'])] ?? _s(m['payment_status']),
    ]),
    fields: const [
      FieldDef('code', 'Sipariş No'),
      FieldDef('status', 'Durum'),
      FieldDef('payment_status', 'Ödeme Durumu'),
      FieldDef('delivery_status', 'Teslim Durumu'),
      FieldDef('grand_total', 'Genel Toplam', type: FieldType.number),
      FieldDef('paid_amount', 'Ödenen', type: FieldType.number),
      FieldDef('remaining_amount', 'Kalan', type: FieldType.number),
    ],
  ),
  // Iade / degisim: ozel modul (features/returns); burada yalniz menu/baslik.
  ModuleConfig(
    key: 'returns',
    path: 'returns',
    title: 'İade / Değişim',
    icon: Icons.assignment_return_outlined,
    color: const Color(0xFFDC2626),
    canWrite: false,
    itemTitle: (m) => _s(m['code']),
    itemSubtitle: (m) => money(m['net_amount'], currency: _cur(m)),
  ),
  ModuleConfig(
    key: 'payments',
    path: 'payments',
    title: 'Tahsilat',
    icon: Icons.account_balance_wallet_outlined,
    color: const Color(0xFFD97706),
    canWrite: false, // tahsilat olusturma dagitim/kasa gerektirir (sonraki faz)
    itemTitle: (m) => _join([
      _paymentMethodLabels[_s(m['method'])] ?? _s(m['method']),
      money(m['amount'], currency: _cur(m)),
    ]),
    itemSubtitle: (m) => _join([
      _paymentRecordStatus[_s(m['status'])] ?? _s(m['status']),
      dayText(m['received_at']),
    ]),
    fields: const [
      FieldDef('code', 'Kod'),
      FieldDef('method', 'Yöntem'),
      FieldDef('amount', 'Tutar', type: FieldType.number),
      FieldDef('currency', 'Döviz'),
      FieldDef('status', 'Durum'),
      FieldDef('reference_no', 'Referans No'),
      FieldDef('note', 'Not', type: FieldType.multiline),
    ],
  ),
  ModuleConfig(
    key: 'tasks',
    path: 'tasks',
    title: 'Görevler',
    icon: Icons.checklist_outlined,
    color: const Color(0xFFDB2777),
    itemTitle: (m) => _s(m['title']),
    itemSubtitle: (m) => _join([
      taskStatusLabels[_s(m['status'])] ?? _s(m['status']),
      taskPriorityLabels[_s(m['priority'])] ?? _s(m['priority']),
    ]),
    fields: const [
      FieldDef('title', 'Başlık', required: true, group: 'Görev'),
      FieldDef('priority', 'Öncelik',
          type: FieldType.select,
          options: ['low', 'normal', 'high'],
          optionLabels: {'low': 'Düşük', 'normal': 'Normal', 'high': 'Yüksek'},
          group: 'Görev'),
      FieldDef('due_date', 'Bitiş (gün ve saat)',
          type: FieldType.dateTime, group: 'Görev'),
      FieldDef('description', 'Açıklama',
          type: FieldType.multiline, group: 'Görev'),
      FieldDef('requires_media_on_complete', 'Tamamlamak için medya zorunlu',
          type: FieldType.toggle, group: 'Ayarlar'),
    ],
  ),
];

ModuleConfig? moduleByKey(String key) {
  for (final c in kModuleConfigs) {
    if (c.key == key) return c;
  }
  return null;
}
