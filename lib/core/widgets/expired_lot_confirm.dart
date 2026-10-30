import 'package:flutter/material.dart';

import '../network/api_error.dart';
import '../theme/app_theme.dart';

/// SKT'si gecmis parti onayi. [run] once onaysiz cagrilir; API `400
/// expired_lot` donerse kullaniciya sorulur, "Yine de ver" derse
/// `allowExpired = true` ile tekrar cagrilir. Diger hatalar aynen firlatilir.
/// Donus: [run]'in sonucu; kullanici vazgecerse null.
Future<T?> runWithExpiredConfirm<T>(
    BuildContext context, Future<T> Function(bool allowExpired) run) async {
  try {
    return await run(false);
  } catch (e) {
    final names = expiredLotNames(e);
    if (names == null || !context.mounted) rethrow;
    final p = context.palette;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        icon: Icon(Icons.event_busy_outlined, color: p.danger),
        title: const Text('SKT geçmiş parti'),
        content: Text(
            '$names partisinin son kullanma tarihi geçmiş. Yine de bu partiden '
            'çıkış yapılsın mı? İşlem kayıtlara onaylı olarak geçer.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Vazgeç')),
          FilledButton(
              style: FilledButton.styleFrom(backgroundColor: p.danger),
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Yine de ver')),
        ],
      ),
    );
    if (ok != true) return null;
    return run(true);
  }
}
