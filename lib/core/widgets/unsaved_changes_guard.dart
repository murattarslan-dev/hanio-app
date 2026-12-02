import 'package:material_ui/material_ui.dart';

import 'confirm_dialog.dart';

/// Formu kaydedilmemis degisiklik varken kapatmaya karsi korur.
///
/// - Donanim/tarayici geri tusu ve kabuk geri oku (`maybePop`) [dirty] iken
///   onay sorar; onaylanirsa sayfa kapanir.
/// - Kabugun kendi gezintileri (web ust menu, ana sayfa) once
///   [UnsavedChangesGuard.allowLeave] ile sorar.
/// - Formdaki "Vazgeç" dugmesi [UnsavedChangesGuard.leave] cagirir.
/// - Kayit basarili olunca gezinmeden once `_dirty = false` yapilir ya da
///   `leave(context, force: true)` ile onaysiz cikilir.
class UnsavedChangesGuard extends StatefulWidget {
  const UnsavedChangesGuard(
      {super.key, required this.dirty, required this.child});

  final bool dirty;
  final Widget child;

  static final Set<_UnsavedChangesGuardState> _active = {};

  /// Herhangi bir korunan form kirli mi?
  static bool get anyDirty => _active.any((s) => s.widget.dirty);

  /// Kabuk/menu gezintisinden once: kirli form varsa onay ister.
  static Future<bool> allowLeave(BuildContext context) async {
    if (!anyDirty) return true;
    final ok = await confirmDiscardChanges(context);
    if (ok) {
      for (final s in _active) {
        s._forced = true;
      }
    }
    return ok;
  }

  /// Formun kendi "Vazgeç"/kapat dugmesi: kirliyse sorar, sonra geri gider
  /// (gidilemiyorsa [fallback] calisir). [force] onaysiz cikar (kayit sonrasi).
  static Future<void> leave(BuildContext context,
      {VoidCallback? fallback, bool force = false}) async {
    // Form State'inin kendi context'i guard'in USTUNDE kalir (guard'i o
    // ciziyor); o durumda atadan bulunamaz, acik guard'larin kirliligine bakilir.
    final state = context.findAncestorStateOfType<_UnsavedChangesGuardState>();
    final dirty = state?.widget.dirty ?? anyDirty;
    if (!force && dirty) {
      if (!await confirmDiscardChanges(context)) return;
    }
    if (state != null) {
      state._forced = true;
    } else {
      for (final s in _active) {
        s._forced = true;
      }
    }
    if (!context.mounted) return;
    // En yakin Navigator: kok navigatore itilen sayfa ve diyaloglarda da dogru
    // olani kapatir (go_router'in context.pop'u ust yigini secebilir).
    final nav = Navigator.maybeOf(context);
    if (nav != null && nav.canPop()) {
      nav.pop();
    } else {
      fallback?.call();
    }
  }

  @override
  State<UnsavedChangesGuard> createState() => _UnsavedChangesGuardState();
}

class _UnsavedChangesGuardState extends State<UnsavedChangesGuard> {
  bool _forced = false;

  @override
  void initState() {
    super.initState();
    UnsavedChangesGuard._active.add(this);
  }

  @override
  void dispose() {
    UnsavedChangesGuard._active.remove(this);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: !widget.dirty || _forced,
      onPopInvokedWithResult: (didPop, result) async {
        if (didPop) return;
        final ok = await confirmDiscardChanges(context);
        if (!ok || !context.mounted) return;
        setState(() => _forced = true);
        // canPop guncellensin diye bir kare bekle, sonra kapat.
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (context.mounted) Navigator.of(context).pop(result);
        });
      },
      child: widget.child,
    );
  }
}
