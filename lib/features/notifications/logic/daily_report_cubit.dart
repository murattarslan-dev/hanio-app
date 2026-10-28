import 'package:bloc/bloc.dart';
import 'package:equatable/equatable.dart';

import '../../../core/network/api_error.dart';
import '../data/daily_report.dart';
import '../data/notification_item.dart';
import '../data/notification_repository.dart';

class DailyReportState extends Equatable {
  const DailyReportState({this.loading = true, this.item, this.error});

  final bool loading;
  final NotificationItem? item;
  final String? error;

  DailyReport? get report =>
      item == null ? null : DailyReport.fromJson(item!.data);

  @override
  List<Object?> get props => [loading, item, error];
}

/// Gunluk rapor detayi: kaydi yukler, okunmadiysa okundu yapar.
/// [onUnread] okunmamis sayisi degisince (rozet) cagrilir.
class DailyReportCubit extends Cubit<DailyReportState> {
  DailyReportCubit(this._repo, this.id, {this.onUnread})
      : super(const DailyReportState()) {
    load();
  }

  final NotificationRepository _repo;
  final String id;
  final void Function(int unread)? onUnread;

  Future<void> load() async {
    emit(const DailyReportState());
    try {
      final item = await _repo.get(id);
      emit(DailyReportState(loading: false, item: item));
      if (!item.isRead) {
        try {
          onUnread?.call(await _repo.markRead(id));
        } catch (_) {
          // Sessiz: rozet bir sonraki yenilemede duzelir.
        }
      }
    } catch (e) {
      emit(DailyReportState(loading: false, error: apiErrorMessage(e)));
    }
  }
}
