import 'package:bloc/bloc.dart';
import 'package:equatable/equatable.dart';

import '../../../core/network/api_error.dart';
import '../data/notification_item.dart';
import '../data/notification_repository.dart';

enum NotificationsStatus { loading, loaded, error }

class NotificationsState extends Equatable {
  const NotificationsState({
    this.status = NotificationsStatus.loading,
    this.items = const [],
    this.page = 1,
    this.total = 0,
    this.unread = 0,
    this.loadingMore = false,
    this.error,
    this.loadMoreError,
  });

  final NotificationsStatus status;
  final List<NotificationItem> items;
  final int page; // yuklenen son sayfa
  final int total;
  final int unread;
  final bool loadingMore;
  final String? error;

  /// Sonraki sayfa yuklenemedi: liste sonunda hata + "Tekrar dene" gosterilir,
  /// kaydirma ile otomatik yeniden denenmez.
  final String? loadMoreError;

  bool get hasMore => items.length < total;

  NotificationsState copyWith({
    NotificationsStatus? status,
    List<NotificationItem>? items,
    int? page,
    int? total,
    int? unread,
    bool? loadingMore,
    String? error,
    String? loadMoreError,
  }) =>
      NotificationsState(
        status: status ?? this.status,
        items: items ?? this.items,
        page: page ?? this.page,
        total: total ?? this.total,
        unread: unread ?? this.unread,
        loadingMore: loadingMore ?? this.loadingMore,
        error: error,
        loadMoreError: loadMoreError,
      );

  @override
  List<Object?> get props =>
      [status, items, page, total, unread, loadingMore, error, loadMoreError];
}

/// Bildirim kutusu. [onUnread] okunmamis sayisi degisince (rozet) cagrilir.
class NotificationsCubit extends Cubit<NotificationsState> {
  NotificationsCubit(this._repo, {this.onUnread})
      : super(const NotificationsState()) {
    load();
  }

  final NotificationRepository _repo;
  final void Function(int unread)? onUnread;

  static const pageSize = 20;

  Future<void> load() async {
    emit(state.copyWith(status: NotificationsStatus.loading));
    try {
      final r = await _repo.list(page: 1, limit: pageSize);
      emit(state.copyWith(
          status: NotificationsStatus.loaded,
          items: r.items,
          page: 1,
          total: r.total,
          unread: r.unread));
      onUnread?.call(r.unread);
    } catch (e) {
      emit(state.copyWith(
          status: NotificationsStatus.error, error: apiErrorMessage(e)));
    }
  }

  /// Kaydirmayla cagrilir; onceki deneme hata verdiyse [retry] olmadan
  /// tekrar denemez (sonsuz istek/spinner olmasin).
  Future<void> loadMore({bool retry = false}) async {
    if (!state.hasMore || state.loadingMore) return;
    if (state.loadMoreError != null && !retry) return;
    emit(state.copyWith(loadingMore: true));
    try {
      final next = state.page + 1;
      final r = await _repo.list(page: next, limit: pageSize);
      final seen = {for (final n in state.items) n.id};
      emit(state.copyWith(
        items: [...state.items, ...r.items.where((n) => !seen.contains(n.id))],
        page: next,
        total: r.total,
        unread: r.unread,
        loadingMore: false,
      ));
      onUnread?.call(r.unread);
    } catch (e) {
      emit(state.copyWith(
          loadingMore: false, loadMoreError: apiErrorMessage(e)));
    }
  }

  /// Kayit acilmadan once okundu yapilir; hata olsa da hedef acilir.
  Future<void> markRead(NotificationItem n) async {
    if (n.isRead) return;
    final now = DateTime.now();
    emit(state.copyWith(
      items: [
        for (final x in state.items) x.id == n.id ? x.markedRead(now) : x
      ],
      unread: state.unread > 0 ? state.unread - 1 : 0,
    ));
    onUnread?.call(state.unread);
    try {
      final unread = await _repo.markRead(n.id);
      emit(state.copyWith(unread: unread));
      onUnread?.call(unread);
    } catch (_) {
      // Sessiz: bir sonraki yuklemede sunucudaki durum gelir.
    }
  }

  Future<String?> markAllRead() async {
    try {
      await _repo.markAllRead();
      final now = DateTime.now();
      emit(state.copyWith(
          items: [for (final x in state.items) x.markedRead(now)], unread: 0));
      onUnread?.call(0);
      return null;
    } catch (e) {
      return apiErrorMessage(e);
    }
  }
}
