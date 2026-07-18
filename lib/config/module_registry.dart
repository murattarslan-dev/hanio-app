import 'package:flutter/material.dart';

import '../features/crud/model/field_def.dart';
import '../features/crud/model/module_config.dart';

String _s(dynamic v) => v?.toString() ?? '';

/// Tum moduller. Home kartlari, sidebar ve CRUD ekranlari bunu kullanir.
final List<ModuleConfig> kModuleConfigs = [
  ModuleConfig(
    key: 'customers',
    path: 'customers',
    title: 'Partnerler',
    icon: Icons.handshake_outlined,
    color: const Color(0xFF0F6E56),
    itemTitle: (m) => _s(m['name']),
    itemSubtitle: (m) {
      final roles = [
        if (m['is_customer'] == true) 'Musteri',
        if (m['is_supplier'] == true) 'Tedarikci',
      ].join('/');
      final b = 'Bakiye: ${_s(m['current_balance'] ?? 0)}';
      return roles.isEmpty ? b : '$roles  ·  $b';
    },
    fields: const [
      FieldDef('name', 'Ad / Unvan', required: true),
      FieldDef('type', 'Tip', type: FieldType.select, options: ['bireysel', 'kurumsal']),
      FieldDef('is_customer', 'Musteri', type: FieldType.toggle, defaultBool: true),
      FieldDef('is_supplier', 'Tedarikci', type: FieldType.toggle),
      FieldDef('phone', 'Telefon', type: FieldType.phone),
      FieldDef('email', 'E-posta', type: FieldType.email),
      FieldDef('tax_number', 'Vergi No'),
      FieldDef('city', 'Sehir'),
      FieldDef('credit_limit', 'Kredi Limiti', type: FieldType.number),
      FieldDef('payment_term_days', 'Vade (gun)', type: FieldType.number),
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
    itemSubtitle: (m) => '${_s(m['status'])}  ·  ${_s(m['estimated_value'] ?? 0)}',
    fields: const [
      FieldDef('name', 'Ad', required: true),
      FieldDef('phone', 'Telefon', type: FieldType.phone),
      FieldDef('email', 'E-posta', type: FieldType.email),
      FieldDef('source', 'Kaynak'),
      FieldDef('status', 'Durum',
          type: FieldType.select,
          options: ['new', 'contacted', 'qualified', 'proposal', 'won', 'lost']),
      FieldDef('estimated_value', 'Tahmini Deger', type: FieldType.number),
      FieldDef('probability', 'Olasilik (%)', type: FieldType.number),
      FieldDef('notes', 'Not', type: FieldType.multiline),
    ],
  ),
  ModuleConfig(
    key: 'visits',
    path: 'visits',
    title: 'Ziyaretler',
    icon: Icons.location_on_outlined,
    color: const Color(0xFFEA580C),
    itemTitle: (m) => _s(m['purpose']).isEmpty ? 'Ziyaret' : _s(m['purpose']),
    itemSubtitle: (m) => '${_s(m['type'])}  ·  ${_s(m['outcome'])}',
    fields: const [
      FieldDef('type', 'Tip', type: FieldType.select, options: ['planned', 'unplanned']),
      FieldDef('purpose', 'Amac'),
      FieldDef('outcome', 'Sonuc'),
      FieldDef('next_action', 'Sonraki adim'),
      FieldDef('notes', 'Not', type: FieldType.multiline),
    ],
  ),
  ModuleConfig(
    key: 'products',
    path: 'products',
    title: 'Urunler',
    icon: Icons.inventory_2_outlined,
    color: const Color(0xFF7C3AED),
    itemTitle: (m) => _s(m['name']),
    itemSubtitle: (m) => '${_s(m['sku'])}  ·  ${_s(m['price'] ?? 0)} ${_s(m['currency'])}',
    fields: const [
      FieldDef('name', 'Ad', required: true),
      FieldDef('sku', 'SKU'),
      FieldDef('brand', 'Marka'),
      FieldDef('category', 'Kategori'),
      FieldDef('price', 'Satis Fiyati', type: FieldType.number),
      FieldDef('currency', 'Satis Dovizi',
          type: FieldType.select, options: ['TRY', 'USD', 'EUR']),
      FieldDef('cost', 'Alis Fiyati', type: FieldType.number),
      FieldDef('cost_currency', 'Alis Dovizi',
          type: FieldType.select, options: ['TRY', 'USD', 'EUR']),
      FieldDef('unit', 'Birim'),
      FieldDef('tax_rate', 'KDV (%)', type: FieldType.number),
      FieldDef('description', 'Aciklama', type: FieldType.multiline),
    ],
  ),
  ModuleConfig(
    key: 'warehouses',
    path: 'warehouses',
    title: 'Depolar',
    icon: Icons.warehouse_outlined,
    color: const Color(0xFF0891B2),
    itemTitle: (m) => _s(m['name']),
    itemSubtitle: (m) => '${_s(m['type'])}  ·  ${_s(m['city'])}',
    fields: const [
      FieldDef('name', 'Ad', required: true),
      FieldDef('type', 'Tip', type: FieldType.select, options: ['main', 'vehicle', 'store']),
      FieldDef('vehicle_plate', 'Arac Plakasi'),
      FieldDef('city', 'Sehir'),
      FieldDef('address', 'Adres', type: FieldType.multiline),
      FieldDef('phone', 'Telefon', type: FieldType.phone),
    ],
  ),
  ModuleConfig(
    key: 'orders',
    path: 'orders',
    title: 'Siparisler',
    icon: Icons.receipt_long_outlined,
    color: const Color(0xFF059669),
    canWrite: false, // olusturma kalem secimi gerektirir (sonraki faz)
    itemTitle: (m) => _s(m['code']).isEmpty ? 'Siparis' : _s(m['code']),
    itemSubtitle: (m) => '${_s(m['grand_total'] ?? 0)}  ·  ${_s(m['payment_status'])}',
    fields: const [
      FieldDef('code', 'Siparis No'),
      FieldDef('status', 'Durum'),
      FieldDef('payment_status', 'Odeme Durumu'),
      FieldDef('delivery_status', 'Teslim Durumu'),
      FieldDef('grand_total', 'Genel Toplam', type: FieldType.number),
      FieldDef('paid_amount', 'Odenen', type: FieldType.number),
      FieldDef('remaining_amount', 'Kalan', type: FieldType.number),
    ],
  ),
  ModuleConfig(
    key: 'payments',
    path: 'payments',
    title: 'Tahsilat',
    icon: Icons.account_balance_wallet_outlined,
    color: const Color(0xFFD97706),
    canWrite: false, // tahsilat olusturma dagitim/kasa gerektirir (sonraki faz)
    itemTitle: (m) => '${_s(m['method'])}  ·  ${_s(m['amount'] ?? 0)} ${_s(m['currency'])}',
    itemSubtitle: (m) => '${_s(m['status'])}  ·  ${_s(m['received_at'])}',
    fields: const [
      FieldDef('code', 'Kod'),
      FieldDef('method', 'Yontem'),
      FieldDef('amount', 'Tutar', type: FieldType.number),
      FieldDef('currency', 'Doviz'),
      FieldDef('status', 'Durum'),
      FieldDef('reference_no', 'Referans No'),
      FieldDef('note', 'Not', type: FieldType.multiline),
    ],
  ),
  ModuleConfig(
    key: 'tasks',
    path: 'tasks',
    title: 'Gorevler',
    icon: Icons.checklist_outlined,
    color: const Color(0xFFDB2777),
    itemTitle: (m) => _s(m['title']),
    itemSubtitle: (m) => '${_s(m['status'])}  ·  ${_s(m['priority'])}',
    fields: const [
      FieldDef('title', 'Baslik', required: true),
      FieldDef('description', 'Aciklama', type: FieldType.multiline),
      FieldDef('priority', 'Oncelik',
          type: FieldType.select, options: ['low', 'normal', 'high']),
      FieldDef('requires_media_on_complete', 'Tamamlamak icin medya zorunlu',
          type: FieldType.toggle),
    ],
  ),
];

ModuleConfig? moduleByKey(String key) {
  for (final c in kModuleConfigs) {
    if (c.key == key) return c;
  }
  return null;
}
