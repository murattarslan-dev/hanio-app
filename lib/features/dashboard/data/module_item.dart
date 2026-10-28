import 'package:flutter/material.dart';

/// Uygulama modulleri (home ekranindaki kart/menu ogeleri).
/// Su an navigasyon yok; ileride her biri ilgili modul ekranina gidecek.
class ModuleItem {
  const ModuleItem(this.icon, this.title, this.color);
  final IconData icon;
  final String title;
  final Color color;
}

const kModules = <ModuleItem>[
  ModuleItem(Icons.people_alt_outlined, 'Müşteriler', Color(0xFF0F766E)),
  ModuleItem(Icons.person_add_alt_1_outlined, 'Adaylar', Color(0xFF2563EB)),
  ModuleItem(Icons.location_on_outlined, 'Ziyaretler', Color(0xFFEA580C)),
  ModuleItem(Icons.inventory_2_outlined, 'Ürünler', Color(0xFF7C3AED)),
  ModuleItem(Icons.warehouse_outlined, 'Depolar', Color(0xFF0891B2)),
  ModuleItem(Icons.receipt_long_outlined, 'Siparişler', Color(0xFF059669)),
  ModuleItem(
      Icons.account_balance_wallet_outlined, 'Tahsilat', Color(0xFFD97706)),
  ModuleItem(Icons.checklist_outlined, 'Görevler', Color(0xFFDB2777)),
];
