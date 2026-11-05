import 'package:flutter/material.dart';

import '../core/utils/format.dart';
import '../features/crud/model/field_def.dart';
import '../features/crud/model/module_config.dart';
import '../features/leads/logic/lead_rules.dart';
import '../features/tasks/data/task.dart'
    show taskPriorityLabels, taskStatusLabels;
import '../features/visits/logic/visit_rules.dart' show visitTypeLabels;
import '../l10n/l10n.dart';

String _s(dynamic v) => v?.toString() ?? '';

/// Kayittaki para birimi; yoksa TRY.
String _cur(Map<String, dynamic> m, [String key = 'currency']) =>
    _s(m[key]).isEmpty ? 'TRY' : _s(m[key]);

/// Bos parcalari atarak " · " ile birlestirir.
String _join(List<String> parts) =>
    parts.where((e) => e.trim().isNotEmpty).join('  ·  ');

String _paymentStatusLabel(AppLocalizations l, String k) => switch (k) {
      'unpaid' => l.configPaymentStatusUnpaid,
      'partial' => l.configPaymentStatusPartial,
      'paid' => l.configPaymentStatusPaid,
      _ => k,
    };

String _paymentMethodLabel(AppLocalizations l, String k) => switch (k) {
      'cash' => l.configPaymentMethodCash,
      'credit_card' => l.configPaymentMethodCreditCard,
      'eft' => l.configPaymentMethodEft,
      'check' => l.configPaymentMethodCheck,
      'promissory_note' => l.configPaymentMethodNote,
      _ => k,
    };

String _paymentRecordStatus(AppLocalizations l, String k) => switch (k) {
      'cleared' => l.configPaymentRecordCleared,
      'pending' => l.configPaymentRecordPending,
      'bounced' => l.configPaymentRecordBounced,
      'cancelled' => l.configPaymentRecordCancelled,
      'draft' => l.configPaymentRecordDraft,
      _ => k,
    };

/// Tum moduller. Home kartlari, sidebar ve CRUD ekranlari bunu kullanir.
final List<ModuleConfig> kModuleConfigs = [
  ModuleConfig(
    key: 'customers',
    path: 'customers',
    title: 'Partnerler',
    icon: Icons.handshake_outlined,
    color: const Color(0xFF0F766E),
    itemTitle: (m, l) => _s(m['name']),
    itemSubtitle: (m, l) {
      final roles = [
        if (m['is_customer'] == true) l.configRoleCustomer,
        if (m['is_supplier'] == true) l.configRoleSupplier,
      ].join('/');
      final b =
          l.configCustomerBalance(money(m['current_balance'], currency: 'TRY'));
      return roles.isEmpty ? b : '$roles  ·  $b';
    },
    fields: const [
      FieldDef('name', 'Ad / Unvan', required: true),
      FieldDef('code', 'Kod'),
      FieldDef('type', 'Tip',
          type: FieldType.select, options: ['bireysel', 'kurumsal']),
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
          type: FieldType.select, options: ['erkek', 'kadin', 'diger']),
      FieldDef('source', 'Kaynak'),
      FieldDef('status', 'Durum',
          type: FieldType.select, options: ['active', 'passive', 'potential']),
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
    itemTitle: (m, l) => _s(m['name']),
    itemSubtitle: (m, l) => _join([
      leadStatusLabel(l, _s(m['status'])),
      leadValueText(m) ?? '',
    ]),
    fields: const [
      FieldDef('name', 'Ad / Unvan', required: true, group: 'contact'),
      FieldDef('code', 'Kod', group: 'contact'),
      FieldDef('first_name', 'Ad', group: 'contact', half: true),
      FieldDef('last_name', 'Soyad', group: 'contact', half: true),
      FieldDef('company_name', 'Firma Adı', group: 'contact'),
      FieldDef('phone', 'Telefon',
          type: FieldType.phone, group: 'contact', half: true),
      FieldDef('phone2', 'Telefon 2',
          type: FieldType.phone, group: 'contact', half: true),
      FieldDef('whatsapp', 'WhatsApp',
          type: FieldType.phone, group: 'contact', half: true),
      FieldDef('email', 'E-posta',
          type: FieldType.email, group: 'contact', half: true),
      FieldDef('status', 'Durum',
          type: FieldType.select,
          options: ['new', 'contacted', 'qualified', 'proposal', 'won', 'lost'],
          group: 'opportunity'),
      FieldDef('estimated_value', 'Tahmini Değer',
          type: FieldType.number, group: 'opportunity', half: true),
      FieldDef('currency', 'Döviz',
          type: FieldType.select,
          options: ['TRY', 'USD', 'EUR'],
          group: 'opportunity',
          half: true),
      FieldDef('probability', 'Olasılık (%)',
          type: FieldType.number, group: 'opportunity', half: true, max: 100),
      FieldDef('expected_close_date', 'Tahmini Kapanış',
          type: FieldType.date, group: 'opportunity', half: true),
      FieldDef('source', 'Kaynak', group: 'opportunity', half: true),
      FieldDef('medium', 'Mecra', group: 'opportunity', half: true),
      FieldDef('campaign', 'Kampanya', group: 'opportunity'),
      FieldDef('address', 'Adres', type: FieldType.multiline, group: 'address'),
      FieldDef('city', 'Şehir', group: 'address', half: true),
      FieldDef('district', 'İlçe', group: 'address', half: true),
      FieldDef('location', 'Konum', type: FieldType.location, group: 'address'),
      FieldDef('lost_reason', 'Kayıp Nedeni', group: 'other'),
      FieldDef('notes', 'Not', type: FieldType.multiline, group: 'other'),
    ],
  ),
  ModuleConfig(
    key: 'visits',
    path: 'visits',
    title: 'Ziyaretler',
    icon: Icons.location_on_outlined,
    color: const Color(0xFFEA580C),
    itemTitle: (m, l) =>
        _s(m['purpose']).isEmpty ? l.configVisitFallback : _s(m['purpose']),
    itemSubtitle: (m, l) => _join([
      visitTypeLabels[_s(m['type'])] ?? _s(m['type']),
      _s(m['outcome']),
    ]),
    fields: const [
      FieldDef('type', 'Tip',
          type: FieldType.select, options: ['planned', 'unplanned']),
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
    itemTitle: (m, l) => _s(m['name']),
    itemSubtitle: (m, l) =>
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
    itemTitle: (m, l) => _s(m['name']),
    itemSubtitle: (m, l) => money(m['price'], currency: _cur(m)),
  ),
  // Seri / lot (UTS) takibi: ozel modul (features/entitlements); burada yalniz menu/baslik.
  ModuleConfig(
    key: 'serials',
    path: 'serials',
    title: 'Seri / Lot Takibi',
    icon: Icons.qr_code_2,
    color: const Color(0xFF7C3AED),
    itemTitle: (m, l) => _s(m['serial_no'] ?? m['lot_no']),
    itemSubtitle: (m, l) => _s(m['customer_name']),
  ),
  ModuleConfig(
    key: 'warehouses',
    path: 'warehouses',
    title: 'Depolar',
    icon: Icons.warehouse_outlined,
    color: const Color(0xFF0891B2),
    itemTitle: (m, l) => _s(m['name']),
    itemSubtitle: (m, l) => _join([
      _optionLabel(l, 'warehouses', 'type', _s(m['type'])) ?? _s(m['type']),
      _s(m['city']),
    ]),
    fields: const [
      FieldDef('name', 'Ad', required: true, group: 'warehouse'),
      FieldDef('type', 'Tip',
          type: FieldType.select,
          options: ['main', 'vehicle', 'store'],
          group: 'warehouse',
          half: true),
      FieldDef('vehicle_plate', 'Araç Plakası', group: 'warehouse', half: true),
      FieldDef('city', 'Şehir', group: 'contact', half: true),
      FieldDef('phone', 'Telefon',
          type: FieldType.phone, group: 'contact', half: true),
      FieldDef('address', 'Adres', type: FieldType.multiline, group: 'contact'),
    ],
  ),
  ModuleConfig(
    key: 'orders',
    path: 'orders',
    title: 'Siparişler',
    icon: Icons.receipt_long_outlined,
    color: const Color(0xFF059669),
    canWrite: false, // olusturma kalem secimi gerektirir (sonraki faz)
    itemTitle: (m, l) =>
        _s(m['code']).isEmpty ? l.configOrderFallback : _s(m['code']),
    itemSubtitle: (m, l) => _join([
      money(m['grand_total'], currency: _cur(m)),
      _paymentStatusLabel(l, _s(m['payment_status'])),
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
    itemTitle: (m, l) => _s(m['code']),
    itemSubtitle: (m, l) => money(m['net_amount'], currency: _cur(m)),
  ),
  ModuleConfig(
    key: 'payments',
    path: 'payments',
    title: 'Tahsilat',
    icon: Icons.account_balance_wallet_outlined,
    color: const Color(0xFFD97706),
    canWrite: false, // tahsilat olusturma dagitim/kasa gerektirir (sonraki faz)
    itemTitle: (m, l) => _join([
      _paymentMethodLabel(l, _s(m['method'])),
      money(m['amount'], currency: _cur(m)),
    ]),
    itemSubtitle: (m, l) => _join([
      _paymentRecordStatus(l, _s(m['status'])),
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
    itemTitle: (m, l) => _s(m['title']),
    itemSubtitle: (m, l) => _join([
      taskStatusLabels[_s(m['status'])] ?? _s(m['status']),
      taskPriorityLabels[_s(m['priority'])] ?? _s(m['priority']),
    ]),
    fields: const [
      FieldDef('title', 'Başlık', required: true, group: 'task'),
      FieldDef('priority', 'Öncelik',
          type: FieldType.select,
          options: ['low', 'normal', 'high'],
          group: 'task'),
      FieldDef('due_date', 'Bitiş (gün ve saat)',
          type: FieldType.dateTime, group: 'task'),
      FieldDef('description', 'Açıklama',
          type: FieldType.multiline, group: 'task'),
      FieldDef('requires_media_on_complete', 'Tamamlamak için medya zorunlu',
          type: FieldType.toggle, group: 'settings'),
    ],
  ),
];

ModuleConfig? moduleByKey(String key) {
  for (final c in kModuleConfigs) {
    if (c.key == key) return c;
  }
  return null;
}

// ---------------------------------------------------------------------------
// Yerellestirme. ModuleConfig/FieldDef sabit (const) kalir: [ModuleConfig.title]
// ve [FieldDef.label] BuildContext'siz kullanimlar (kabuk) ve kayit disi
// moduller icin Turkce yedektir. Ekranda gosterilen metin asagidaki
// fonksiyonlarla lib/l10n/parts/config.arb'den gelir.

/// Modul basligi (yerellestirilmis); bilinmeyen modulde [ModuleConfig.title].
String moduleTitle(AppLocalizations l, ModuleConfig c) => switch (c.key) {
      'customers' => l.configModuleCustomers,
      'leads' => l.configModuleLeads,
      'visits' => l.configModuleVisits,
      'products' => l.configModuleProducts,
      'bundles' => l.configModuleBundles,
      'serials' => l.configModuleSerials,
      'warehouses' => l.configModuleWarehouses,
      'orders' => l.configModuleOrders,
      'returns' => l.configModuleReturns,
      'payments' => l.configModulePayments,
      'tasks' => l.configModuleTasks,
      _ => c.title,
    };

/// Form bolum basligi ([FieldDef.group] kimligi); bilinmeyen kimlik aynen.
String fieldGroupLabel(AppLocalizations l, String group) => switch (group) {
      'contact' => l.configGroupContact,
      'opportunity' => l.configGroupOpportunity,
      'address' => l.configGroupAddress,
      'other' => l.configGroupOther,
      'warehouse' => l.configGroupWarehouse,
      'task' => l.configGroupTask,
      'settings' => l.configGroupSettings,
      _ => group,
    };

/// Alan etiketi; kayitli modulun alani degilse [FieldDef.label].
String fieldLabel(AppLocalizations l, ModuleConfig c, FieldDef f) =>
    (moduleByKey(c.key) == null ? null : _fieldLabel(l, c.key, f.key)) ??
    f.label;

String? _fieldLabel(AppLocalizations l, String module, String field) =>
    switch ((module, field)) {
      ('customers' || 'leads', 'name') => l.configFieldNameOrTitle,
      ('orders', 'code') => l.configFieldOrderCode,
      ('products', 'currency') => l.configFieldSaleCurrency,
      (_, 'name') => l.configFieldName,
      (_, 'code') => l.configFieldCode,
      (_, 'type') => l.configFieldType,
      (_, 'is_customer') => l.configFieldIsCustomer,
      (_, 'is_supplier') => l.configFieldIsSupplier,
      (_, 'segment') => l.configFieldSegment,
      (_, 'category') => l.configFieldCategory,
      (_, 'first_name') => l.configFieldFirstName,
      (_, 'last_name') => l.configFieldLastName,
      (_, 'company_name') => l.configFieldCompanyName,
      (_, 'phone') => l.configFieldPhone,
      (_, 'phone2') => l.configFieldPhone2,
      (_, 'whatsapp') => l.configFieldWhatsapp,
      (_, 'email') => l.configFieldEmail,
      (_, 'website') => l.configFieldWebsite,
      (_, 'tax_number') => l.configFieldTaxNumber,
      (_, 'tax_office') => l.configFieldTaxOffice,
      (_, 'national_id') => l.configFieldNationalId,
      (_, 'birth_date') => l.configFieldBirthDate,
      (_, 'gender') => l.configFieldGender,
      (_, 'source') => l.configFieldSource,
      (_, 'status') => l.configFieldStatus,
      (_, 'rating') => l.configFieldRating,
      (_, 'address') => l.configFieldAddress,
      (_, 'city') => l.configFieldCity,
      (_, 'district') => l.configFieldDistrict,
      (_, 'postal_code') => l.configFieldPostalCode,
      (_, 'location') => l.configFieldLocation,
      (_, 'credit_limit') => l.configFieldCreditLimit,
      (_, 'payment_term_days') => l.configFieldPaymentTermDays,
      (_, 'notes' || 'note') => l.configFieldNotes,
      (_, 'estimated_value') => l.configFieldEstimatedValue,
      (_, 'currency') => l.configFieldCurrency,
      (_, 'probability') => l.configFieldProbability,
      (_, 'expected_close_date') => l.configFieldExpectedCloseDate,
      (_, 'medium') => l.configFieldMedium,
      (_, 'campaign') => l.configFieldCampaign,
      (_, 'lost_reason') => l.configFieldLostReason,
      (_, 'purpose') => l.configFieldPurpose,
      (_, 'outcome') => l.configFieldOutcome,
      (_, 'next_action') => l.configFieldNextAction,
      (_, 'sku') => l.configFieldSku,
      (_, 'brand') => l.configFieldBrand,
      (_, 'price') => l.configFieldPrice,
      (_, 'cost') => l.configFieldCost,
      (_, 'cost_currency') => l.configFieldCostCurrency,
      (_, 'unit') => l.configFieldUnit,
      (_, 'tax_rate') => l.configFieldTaxRate,
      (_, 'description') => l.configFieldDescription,
      (_, 'vehicle_plate') => l.configFieldVehiclePlate,
      (_, 'payment_status') => l.configFieldPaymentStatus,
      (_, 'delivery_status') => l.configFieldDeliveryStatus,
      (_, 'grand_total') => l.configFieldGrandTotal,
      (_, 'paid_amount') => l.configFieldPaidAmount,
      (_, 'remaining_amount') => l.configFieldRemainingAmount,
      (_, 'method') => l.configFieldMethod,
      (_, 'amount') => l.configFieldAmount,
      (_, 'reference_no') => l.configFieldReferenceNo,
      (_, 'title') => l.configFieldTitle,
      (_, 'priority') => l.configFieldPriority,
      (_, 'due_date') => l.configFieldDueDate,
      (_, 'requires_media_on_complete') => l.configFieldRequiresMedia,
      _ => null,
    };

/// Secim alaninin secenek etiketi; sirayla config.arb, [FieldDef.optionLabels],
/// deger.
String optionLabel(
        AppLocalizations l, ModuleConfig c, FieldDef f, String value) =>
    _optionLabel(l, c.key, f.key, value) ?? f.optionLabels?[value] ?? value;

String? _optionLabel(
        AppLocalizations l, String module, String field, String value) =>
    switch ((module, field, value)) {
      ('customers', 'type', 'bireysel') => l.configOptionIndividual,
      ('customers', 'type', 'kurumsal') => l.configOptionCorporate,
      ('customers', 'gender', 'erkek') => l.configOptionMale,
      ('customers', 'gender', 'kadin') => l.configOptionFemale,
      ('customers', 'gender', 'diger') => l.configOptionOtherGender,
      ('customers', 'status', 'active') => l.configOptionActive,
      ('customers', 'status', 'passive') => l.configOptionPassive,
      ('customers', 'status', 'potential') => l.configOptionPotential,
      ('leads', 'status', _) when leadStatuses.contains(value) =>
        leadStatusLabel(l, value),
      ('visits', 'type', 'planned') => l.configOptionPlanned,
      ('visits', 'type', 'unplanned') => l.configOptionUnplanned,
      ('warehouses', 'type', 'main') => l.configOptionMainWarehouse,
      ('warehouses', 'type', 'vehicle') => l.configOptionVehicle,
      ('warehouses', 'type', 'store') => l.configOptionStore,
      ('tasks', 'priority', 'low') => l.configOptionPriorityLow,
      ('tasks', 'priority', 'normal') => l.configOptionPriorityNormal,
      ('tasks', 'priority', 'high') => l.configOptionPriorityHigh,
      _ => null,
    };
