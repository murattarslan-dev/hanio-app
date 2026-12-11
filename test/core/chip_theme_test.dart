import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:hanio_app/core/theme/app_theme.dart';
import 'package:material_ui/material_ui.dart';

/// WCAG 2.x kontrast orani.
double _contrast(Color a, Color b) {
  final la = a.computeLuminance(), lb = b.computeLuminance();
  return (math.max(la, lb) + 0.05) / (math.min(la, lb) + 0.05);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  for (final dark in [false, true]) {
    final name = dark ? 'koyu' : 'acik';
    final theme = dark ? AppTheme.dark() : AppTheme.light();
    final p = theme.extension<AppPalette>()!;
    final chip = theme.chipTheme;
    Color label(Set<WidgetState> s) =>
        WidgetStateProperty.resolveAs<Color?>(chip.labelStyle!.color, s)!;

    test('secili cipte metin ikonla ayni on-renk ($name)', () {
      expect(chip.selectedColor, p.primary);
      expect(chip.checkmarkColor, p.onPrimary);
      expect(label({WidgetState.selected}), p.onPrimary);
      // Pasif ama secili (or. mevcut asama) de okunur.
      expect(label({WidgetState.selected, WidgetState.disabled}), p.onPrimary);
      expect(label({}), p.ink2);
      // Yazi tipi durumdan bagimsiz (Figtree) kalir.
      expect(chip.labelStyle!.fontFamily, isNotNull);
    });

    test('cip metni AA kontrast ($name)', () {
      expect(_contrast(label({WidgetState.selected}), chip.selectedColor!),
          greaterThanOrEqualTo(4.5));
      expect(_contrast(label({}), chip.backgroundColor!),
          greaterThanOrEqualTo(4.5));
      expect(_contrast(label({}), p.surface), greaterThanOrEqualTo(4.5));
    });
  }
}
