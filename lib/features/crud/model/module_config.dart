import 'package:flutter/material.dart';

import '../../../l10n/l10n.dart';
import 'field_def.dart';

/// Bir modulu tanimlar: API yolu, gorunum ve form alanlari.
/// Yeni modul = yeni bir ModuleConfig (jenerik UI gerisini halleder).
class ModuleConfig {
  const ModuleConfig({
    required this.key,
    required this.path,
    required this.title,
    required this.icon,
    required this.color,
    required this.itemTitle,
    this.itemSubtitle,
    this.fields = const [],
    this.canWrite = true,
  });

  final String key; // route anahtari, orn: customers
  final String path; // API yolu, orn: customers
  /// Turkce yedek baslik (BuildContext'siz kullanimlar). Ekranda
  /// `moduleTitle(l, config)` (config/module_registry.dart) kullanilir.
  final String title;
  final IconData icon;
  final Color color;
  final String Function(Map<String, dynamic> item, AppLocalizations l)
      itemTitle;
  final String Function(Map<String, dynamic> item, AppLocalizations l)?
      itemSubtitle;
  final List<FieldDef> fields;
  final bool
      canWrite; // false ise sadece liste/detay/sil (orn: orders, payments)

  String get route => '/home/m/$key';
}
