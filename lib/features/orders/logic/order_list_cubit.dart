import 'package:bloc/bloc.dart';
import 'package:equatable/equatable.dart';

import '../../../core/network/api_error.dart';
import '../data/order_repository.dart';

enum OrderListStatus { loading, loaded, error }

const _keep = Object();

class OrderFilter extends Equatable {
  const OrderFilter({
    this.status = '',
    this.paymentStatus = '',
    this.deliveryStatus = '',
    this.query = '',
    this.customerId,
    this.customerName,
    this.dateFrom,
    this.dateTo,
    this.minTotal,
    this.maxTotal,
  });

  final String status;
  final String paymentStatus;
  final String deliveryStatus;

  /// Serbest arama (musteri adi ya da siparis kodu); sunucuda `q`.
  final String query;
  final String? customerId;

  /// Secili musterinin adi (cip etiketi icin; sunucuya gitmez).
  final String? customerName;
  final String? dateFrom;
  final String? dateTo;
  final double? minTotal;
  final double? maxTotal;

  /// Arama kutusu dahil herhangi bir filtre var mi (bos liste mesaji icin).
  bool get isActive =>
      status.isNotEmpty ||
      paymentStatus.isNotEmpty ||
      query.trim().isNotEmpty ||
      advancedCount > 0;

  /// Hızlı çipler (durum/ödeme) ve arama kutusu dışındaki gelişmiş filtre
  /// sayısı. Müşteri tek filtre sayılır (ad yalnız etiket).
  int get advancedCount =>
      (deliveryStatus.isNotEmpty ? 1 : 0) +
      (customerId != null ? 1 : 0) +
      (dateFrom != null ? 1 : 0) +
      (dateTo != null ? 1 : 0) +
      (minTotal != null ? 1 : 0) +
      (maxTotal != null ? 1 : 0);

  /// Musteri filtresi (id + ad birlikte; null = kaldir).
  OrderFilter withCustomer(String? id, {String? name}) =>
      copyWith(customerId: id, customerName: id == null ? null : name);

  OrderFilter copyWith({
    String? status,
    String? paymentStatus,
    String? deliveryStatus,
    String? query,
    Object? customerId = _keep,
    Object? customerName = _keep,
    Object? dateFrom = _keep,
    Object? dateTo = _keep,
    Object? minTotal = _keep,
    Object? maxTotal = _keep,
  }) =>
      OrderFilter(
        status: status ?? this.status,
        paymentStatus: paymentStatus ?? this.paymentStatus,
        deliveryStatus: deliveryStatus ?? this.deliveryStatus,
        query: query ?? this.query,
        customerId:
            customerId == _keep ? this.customerId : customerId as String?,
        customerName:
            customerName == _keep ? this.customerName : customerName as String?,
        dateFrom: dateFrom == _keep ? this.dateFrom : dateFrom as String?,
        dateTo: dateTo == _keep ? this.dateTo : dateTo as String?,
        minTotal: minTotal == _keep ? this.minTotal : minTotal as double?,
        maxTotal: maxTotal == _keep ? this.maxTotal : maxTotal as double?,
      );

  @override
  List<Object?> get props => [
        status,
        paymentStatus,
        deliveryStatus,
        query,
        customerId,
        customerName,
        dateFrom,
        dateTo,
        minTotal,
        maxTotal
      ];
}

class OrderListState extends Equatable {
  const OrderListState({
    this.status = OrderListStatus.loading,
    this.items = const [],
    this.names = const {},
    this.filter = const OrderFilter(),
    this.page = 1,
    this.pageSize = 20,
    this.total = 0,
    this.error,
  });

  final OrderListStatus status;
  final List<Map<String, dynamic>> items;
  final Map<String, String> names;
  final OrderFilter filter;
  final int page;
  final int pageSize;
  final int total;
  final String? error;

  int get totalPages => total <= 0 ? 1 : ((total + pageSize - 1) ~/ pageSize);

  // orders_list_page geriye donuk erisim
  String get filterStatus => filter.status;
  String get filterPayment => filter.paymentStatus;

  OrderListState copyWith({
    OrderListStatus? status,
    List<Map<String, dynamic>>? items,
    Map<String, String>? names,
    OrderFilter? filter,
    int? page,
    int? total,
    String? error,
  }) =>
      OrderListState(
        status: status ?? this.status,
        items: items ?? this.items,
        names: names ?? this.names,
        filter: filter ?? this.filter,
        page: page ?? this.page,
        pageSize: pageSize,
        total: total ?? this.total,
        error: error,
      );

  @override
  List<Object?> get props =>
      [status, items, names, filter, page, pageSize, total, error];
}

class OrderListCubit extends Cubit<OrderListState> {
  /// [customerId] verilirse liste o musteriyle filtreli acilir (partner
  /// detayindan "Tumu" gibi); adi yuklemede cozulur.
  OrderListCubit(this._repo, {String? customerId})
      : super(OrderListState(
            filter: OrderFilter(customerId: _blankToNull(customerId)))) {
    load();
  }

  final OrderRepository _repo;
  int _loadSeq = 0;

  static String? _blankToNull(String? s) =>
      s == null || s.trim().isEmpty ? null : s.trim();

  Future<void> load() async {
    final seq = ++_loadSeq;
    emit(state.copyWith(status: OrderListStatus.loading));
    try {
      final f = state.filter;
      final r = await _repo.list(
        status: f.status,
        paymentStatus: f.paymentStatus,
        deliveryStatus: f.deliveryStatus,
        customerId: f.customerId,
        dateFrom: f.dateFrom,
        dateTo: f.dateTo,
        minTotal: f.minTotal,
        maxTotal: f.maxTotal,
        page: state.page,
        limit: state.pageSize,
        query: f.query,
      );
      // Ad haritasi satirlardaki customer_name'den birikir (100 kayitlik
      // partner listesi istenmez; filtre cipi icin de kullanilir).
      final names = {
        ...state.names,
        for (final m in r.items)
          if ('${m['customer_name'] ?? ''}'.isNotEmpty)
            '${m['customer_id']}': '${m['customer_name']}',
      };
      final filter = await _withCustomerName(f, r.items, names);
      // Filtre bu arada degistiyse (arama kutusu) eski yanit yazilmaz.
      if (seq != _loadSeq || isClosed) return;
      emit(state.copyWith(
          status: OrderListStatus.loaded,
          items: r.items,
          total: r.total,
          names: names,
          filter: filter));
    } catch (e) {
      if (seq != _loadSeq || isClosed) return;
      emit(state.copyWith(
          status: OrderListStatus.error, error: apiErrorMessage(e)));
    }
  }

  /// Secili musterinin adi yoksa (rota parametresiyle acilis) once listedeki
  /// satirlardan/ad haritasindan, olmazsa sunucudan cozer.
  /// Iptal edilmis teklifleri toplu siler, sonra listeyi yeniler.
  /// Basarida null, hatada Turkce mesaj.
  Future<String?> deleteQuotes(List<String> ids) async {
    try {
      await _repo.deleteQuotes(ids);
    } catch (e) {
      return apiErrorMessage(e);
    }
    await load();
    return null;
  }

  Future<OrderFilter> _withCustomerName(OrderFilter f,
      List<Map<String, dynamic>> items, Map<String, String> names) async {
    final id = f.customerId;
    if (id == null || (f.customerName ?? '').isNotEmpty) return f;
    var name = names[id] ?? '';
    for (final m in items) {
      if ('${m['customer_id'] ?? ''}' == id) {
        name = '${m['customer_name'] ?? ''}';
        if (name.isNotEmpty) break;
      }
    }
    if (name.isEmpty) {
      try {
        name = '${(await _repo.customerDetail(id))['name'] ?? ''}';
      } catch (_) {
        // Yalniz filtre cipinin etiketi; ad cozulemezse filtre yine uygulanir.
      }
    }
    return name.isEmpty ? f : f.copyWith(customerName: name);
  }

  /// Arama kutusu (sayfa 1'e doner). Ayni metin tekrar gelirse istek atilmaz.
  void setQuery(String q) {
    if (q.trim() == state.filter.query.trim()) return;
    emit(state.copyWith(filter: state.filter.copyWith(query: q), page: 1));
    load();
  }

  /// Filtre panelindeki aramali musteri secici icin.
  Future<List<Map<String, dynamic>>> searchPartners(String q) =>
      _repo.searchPartners(q);

  /// Tum filtreleri ve aramayi kaldirir.
  void clearAll() {
    emit(state.copyWith(filter: const OrderFilter(), page: 1));
    load();
  }

  void setStatus(String s) {
    emit(state.copyWith(filter: state.filter.copyWith(status: s), page: 1));
    load();
  }

  void setPayment(String p) {
    emit(state.copyWith(
        filter: state.filter.copyWith(paymentStatus: p), page: 1));
    load();
  }

  void applyFilter(OrderFilter f) {
    emit(state.copyWith(filter: f, page: 1));
    load();
  }

  void setPage(int p) {
    if (p < 1 || p > state.totalPages || p == state.page) return;
    emit(state.copyWith(page: p));
    load();
  }
}
