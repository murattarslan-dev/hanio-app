import 'package:material_ui/material_ui.dart';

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
      FieldDef('name', required: true),
      FieldDef('code'),
      FieldDef('type',
          type: FieldType.select, options: ['bireysel', 'kurumsal']),
      FieldDef('is_customer', type: FieldType.toggle, defaultBool: true),
      FieldDef('is_supplier', type: FieldType.toggle),
      FieldDef('segment'),
      FieldDef('category'),
      FieldDef('first_name'),
      FieldDef('last_name'),
      FieldDef('company_name'),
      FieldDef('phone', type: FieldType.phone),
      FieldDef('phone2', type: FieldType.phone),
      FieldDef('whatsapp', type: FieldType.phone),
      FieldDef('email', type: FieldType.email),
      FieldDef('website'),
      FieldDef('tax_number'),
      FieldDef('tax_office'),
      FieldDef('national_id'),
      FieldDef('birth_date', type: FieldType.date),
      FieldDef('gender',
          type: FieldType.select, options: ['erkek', 'kadin', 'diger']),
      FieldDef('source'),
      FieldDef('status',
          type: FieldType.select, options: ['active', 'passive', 'potential']),
      FieldDef('rating', type: FieldType.number, max: 5),
      FieldDef('address', type: FieldType.multiline),
      FieldDef('city'),
      FieldDef('district'),
      FieldDef('postal_code'),
      FieldDef('location', type: FieldType.location),
      FieldDef('credit_limit', type: FieldType.number),
      FieldDef('payment_term_days', type: FieldType.number),
      FieldDef('notes', type: FieldType.multiline),
    ],
  ),
  ModuleConfig(
    key: 'leads',
    path: 'leads',
    icon: Icons.person_add_alt_1_outlined,
    color: const Color(0xFF2563EB),
    itemTitle: (m, l) => _s(m['name']),
    itemSubtitle: (m, l) => _join([
      leadStatusLabel(l, _s(m['status'])),
      leadValueText(m) ?? '',
    ]),
    fields: const [
      FieldDef('name', required: true, group: 'contact'),
      FieldDef('code', group: 'contact'),
      FieldDef('first_name', group: 'contact', half: true),
      FieldDef('last_name', group: 'contact', half: true),
      FieldDef('company_name', group: 'contact'),
      FieldDef('phone', type: FieldType.phone, group: 'contact', half: true),
      FieldDef('phone2', type: FieldType.phone, group: 'contact', half: true),
      FieldDef('whatsapp', type: FieldType.phone, group: 'contact', half: true),
      FieldDef('email', type: FieldType.email, group: 'contact', half: true),
      FieldDef('status',
          type: FieldType.select,
          options: ['new', 'contacted', 'qualified', 'proposal', 'won', 'lost'],
          group: 'opportunity'),
      FieldDef('estimated_value',
          type: FieldType.number, group: 'opportunity', half: true),
      FieldDef('currency',
          type: FieldType.select,
          options: ['TRY', 'USD', 'EUR'],
          group: 'opportunity',
          half: true),
      FieldDef('probability',
          type: FieldType.number, group: 'opportunity', half: true, max: 100),
      FieldDef('expected_close_date',
          type: FieldType.date, group: 'opportunity', half: true),
      FieldDef('source', group: 'opportunity', half: true),
      FieldDef('medium', group: 'opportunity', half: true),
      FieldDef('campaign', group: 'opportunity'),
      FieldDef('address', type: FieldType.multiline, group: 'address'),
      FieldDef('city', group: 'address', half: true),
      FieldDef('district', group: 'address', half: true),
      FieldDef('location', type: FieldType.location, group: 'address'),
      FieldDef('lost_reason', group: 'other'),
      FieldDef('notes', type: FieldType.multiline, group: 'other'),
    ],
  ),
  ModuleConfig(
    key: 'visits',
    path: 'visits',
    icon: Icons.location_on_outlined,
    color: const Color(0xFFEA580C),
    itemTitle: (m, l) =>
        _s(m['purpose']).isEmpty ? l.configVisitFallback : _s(m['purpose']),
    itemSubtitle: (m, l) => _join([
      visitTypeLabels[_s(m['type'])] ?? _s(m['type']),
      _s(m['outcome']),
    ]),
    fields: const [
      FieldDef('type',
          type: FieldType.select, options: ['planned', 'unplanned']),
      FieldDef('purpose'),
      FieldDef('planned_at', type: FieldType.dateTime),
      FieldDef('planned_end_at',
          type: FieldType.dateTime, notBefore: 'planned_at'),
      FieldDef('outcome'),
      FieldDef('next_action'),
      FieldDef('notes', type: FieldType.multiline),
    ],
  ),
  ModuleConfig(
    key: 'products',
    path: 'products',
    icon: Icons.inventory_2_outlined,
    color: const Color(0xFF7C3AED),
    itemTitle: (m, l) => _s(m['name']),
    itemSubtitle: (m, l) =>
        _join([_s(m['sku']), money(m['price'], currency: _cur(m))]),
    fields: const [
      FieldDef('name', required: true),
      FieldDef('sku'),
      FieldDef('brand'),
      FieldDef('category'),
      FieldDef('price', type: FieldType.number),
      FieldDef('currency',
          type: FieldType.select, options: ['TRY', 'USD', 'EUR']),
      FieldDef('cost', type: FieldType.number),
      FieldDef('cost_currency',
          type: FieldType.select, options: ['TRY', 'USD', 'EUR']),
      FieldDef('unit'),
      FieldDef('tax_rate', type: FieldType.number, max: 100),
      FieldDef('description', type: FieldType.multiline),
    ],
  ),
  // Urun paketleri: ozel modul (features/bundles); burada yalniz menu/baslik.
  ModuleConfig(
    key: 'bundles',
    path: 'bundles',
    icon: Icons.widgets_outlined,
    color: const Color(0xFFD97706),
    itemTitle: (m, l) => _s(m['name']),
    itemSubtitle: (m, l) => money(m['price'], currency: _cur(m)),
  ),
  // Seri / lot (UTS) takibi: ozel modul (features/entitlements); burada yalniz menu/baslik.
  ModuleConfig(
    key: 'serials',
    path: 'serials',
    icon: Icons.qr_code_2,
    color: const Color(0xFF7C3AED),
    itemTitle: (m, l) => _s(m['serial_no'] ?? m['lot_no']),
    itemSubtitle: (m, l) => _s(m['customer_name']),
  ),
  ModuleConfig(
    key: 'warehouses',
    path: 'warehouses',
    icon: Icons.warehouse_outlined,
    color: const Color(0xFF0891B2),
    itemTitle: (m, l) => _s(m['name']),
    itemSubtitle: (m, l) => _join([
      _optionLabel(l, 'warehouses', 'type', _s(m['type'])) ?? _s(m['type']),
      _s(m['city']),
    ]),
    fields: const [
      FieldDef('name', required: true, group: 'warehouse'),
      FieldDef('type',
          type: FieldType.select,
          options: ['main', 'vehicle', 'store'],
          group: 'warehouse',
          half: true),
      FieldDef('vehicle_plate', group: 'warehouse', half: true),
      FieldDef('city', group: 'contact', half: true),
      FieldDef('phone', type: FieldType.phone, group: 'contact', half: true),
      FieldDef('address', type: FieldType.multiline, group: 'contact'),
    ],
  ),
  ModuleConfig(
    key: 'orders',
    path: 'orders',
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
      FieldDef('code'),
      FieldDef('status'),
      FieldDef('payment_status'),
      FieldDef('delivery_status'),
      FieldDef('grand_total', type: FieldType.number),
      FieldDef('paid_amount', type: FieldType.number),
      FieldDef('remaining_amount', type: FieldType.number),
    ],
  ),
  // Iade / degisim: ozel modul (features/returns); burada yalniz menu/baslik.
  ModuleConfig(
    key: 'returns',
    path: 'returns',
    icon: Icons.assignment_return_outlined,
    color: const Color(0xFFDC2626),
    canWrite: false,
    itemTitle: (m, l) => _s(m['code']),
    itemSubtitle: (m, l) => money(m['net_amount'], currency: _cur(m)),
  ),
  ModuleConfig(
    key: 'payments',
    path: 'payments',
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
      FieldDef('code'),
      FieldDef('method'),
      FieldDef('amount', type: FieldType.number),
      FieldDef('currency'),
      FieldDef('status'),
      FieldDef('reference_no'),
      FieldDef('note', type: FieldType.multiline),
    ],
  ),
  ModuleConfig(
    key: 'tasks',
    path: 'tasks',
    icon: Icons.checklist_outlined,
    color: const Color(0xFFDB2777),
    itemTitle: (m, l) => _s(m['title']),
    itemSubtitle: (m, l) => _join([
      taskStatusLabels[_s(m['status'])] ?? _s(m['status']),
      taskPriorityLabels[_s(m['priority'])] ?? _s(m['priority']),
    ]),
    fields: const [
      FieldDef('title', required: true, group: 'task'),
      FieldDef('priority',
          type: FieldType.select,
          options: ['low', 'normal', 'high'],
          group: 'task'),
      FieldDef('start_at', type: FieldType.dateTime, group: 'task'),
      FieldDef('due_date',
          type: FieldType.dateTime, group: 'task', notBefore: 'start_at'),
      FieldDef('description', type: FieldType.multiline, group: 'task'),
      FieldDef('requires_media_on_complete',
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
// Yerellestirme. ModuleConfig/FieldDef sabit (const) kalir ve metin tasimaz:
// modul basligi, alan/bolum/secenek etiketleri asagidaki fonksiyonlarla
// lib/l10n/parts/config.arb'den gelir. [ModuleConfig.title] ve
// [FieldDef.label] yalniz kayit disi (ornegin testteki) moduller icindir.

/// Modul basligi (yerellestirilmis); bilinmeyen modulde [ModuleConfig.title],
/// o da yoksa anahtar.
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
      _ => c.title ?? c.key,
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

/// Alan etiketi; kayitli modulun alani degilse [FieldDef.label], o da yoksa
/// alan anahtari.
String fieldLabel(AppLocalizations l, ModuleConfig c, FieldDef f) =>
    (moduleByKey(c.key) == null ? null : _fieldLabel(l, c.key, f.key)) ??
    f.label ??
    f.key;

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
      (_, 'start_at') => l.configFieldStartAt,
      ('visits', 'planned_at') => l.configFieldPlannedAt,
      ('visits', 'planned_end_at') => l.configFieldPlannedEndAt,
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
