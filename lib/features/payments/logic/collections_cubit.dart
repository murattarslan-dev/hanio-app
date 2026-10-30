import 'package:bloc/bloc.dart';
import 'package:equatable/equatable.dart';

import '../../../core/network/api_error.dart';
import '../data/payment_repository.dart';

enum CollectionsStatus { loading, loaded, error }

class CollectionsState extends Equatable {
  const CollectionsState({
    this.status = CollectionsStatus.loading,
    this.items = const [],
    this.totals = const {},
    this.bucket = 'overdue',
    this.q = '',
    this.mine = false,
    this.error,
  });

  final CollectionsStatus status;
  final List<Map<String, dynamic>> items;
  final Map<String, dynamic> totals;

  /// API bucket filtresi (bos = tumu).
  final String bucket;
  final String q;
  final bool mine;
  final String? error;

  CollectionsState copyWith({
    CollectionsStatus? status,
    List<Map<String, dynamic>>? items,
    Map<String, dynamic>? totals,
    String? bucket,
    String? q,
    bool? mine,
    String? error,
  }) =>
      CollectionsState(
        status: status ?? this.status,
        items: items ?? this.items,
        totals: totals ?? this.totals,
        bucket: bucket ?? this.bucket,
        q: q ?? this.q,
        mine: mine ?? this.mine,
        error: error,
      );

  @override
  List<Object?> get props => [status, items, totals, bucket, q, mine, error];
}

/// Tahsilat takibi listesi: filtreler sunucuda uygulanir (GET /collections).
class CollectionsCubit extends Cubit<CollectionsState> {
  CollectionsCubit(this._repo) : super(const CollectionsState()) {
    load();
  }

  final PaymentRepository _repo;
  int _seq = 0;

  Future<void> load() async {
    final seq = ++_seq;
    emit(state.copyWith(status: CollectionsStatus.loading));
    try {
      final r = await _repo.collections(
          bucket: state.bucket, q: state.q, mine: state.mine);
      if (seq != _seq || isClosed) return;
      emit(state.copyWith(
          status: CollectionsStatus.loaded, items: r.items, totals: r.totals));
    } catch (e) {
      if (seq != _seq || isClosed) return;
      emit(state.copyWith(
          status: CollectionsStatus.error, error: apiErrorMessage(e)));
    }
  }

  void setBucket(String b) {
    if (b == state.bucket) return;
    emit(state.copyWith(bucket: b));
    load();
  }

  void setQuery(String q) {
    if (q.trim() == state.q) return;
    emit(state.copyWith(q: q.trim()));
    load();
  }

  void setMine(bool v) {
    if (v == state.mine) return;
    emit(state.copyWith(mine: v));
    load();
  }
}
