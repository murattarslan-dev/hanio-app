import 'package:bloc/bloc.dart';
import 'package:flutter/foundation.dart';

import '../data/notification_repository.dart';

/// Global okunmamis bildirim sayisi (kabuktaki zil rozeti). main.dart'ta
/// kurulur; giriste, uygulama one gelince, onplan push'unda ve kutuda
/// okundu islemlerinden sonra guncellenir.
class UnreadBadgeCubit extends Cubit<int> {
  UnreadBadgeCubit([NotificationRepository? repo])
      : _repo = repo,
        super(0);

  NotificationRepository? _repo;
  NotificationRepository get _r => _repo ??= NotificationRepository();

  Future<void> refresh() async {
    try {
      emit(await _r.unreadCount());
    } catch (e) {
      debugPrint('[notifications] okunmamis sayisi alinamadi: $e');
    }
  }

  void set(int count) => emit(count < 0 ? 0 : count);

  void clear() => emit(0);
}
