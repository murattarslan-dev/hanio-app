/// Islem gecmisi filtresi (API GET /activity sorgusu). Saf, testli.
class ActivityFilter {
  const ActivityFilter({
    this.modules = const {},
    this.state = '',
    this.query = '',
    this.userId,
    this.userName,
    this.customerId,
    this.customerName,
    this.dateFrom,
    this.dateTo,
  });

  /// Secili moduller (bos = hepsi): order, payment, return, receipt, count,
  /// movement, visit, task, partner, product, check, transfer.
  final Set<String> modules;

  /// '' (hepsi) | active | cancelled.
  final String state;

  /// Serbest arama: kod, baslik ya da partner adi (sunucuda).
  final String query;
  final String? userId;
  final String? userName;
  final String? customerId;
  final String? customerName;

  /// ISO gun (YYYY-MM-DD), dahil.
  final String? dateFrom;
  final String? dateTo;

  static const _unset = Object();

  ActivityFilter copyWith({
    Set<String>? modules,
    String? state,
    String? query,
    Object? userId = _unset,
    Object? userName = _unset,
    Object? customerId = _unset,
    Object? customerName = _unset,
    Object? dateFrom = _unset,
    Object? dateTo = _unset,
  }) =>
      ActivityFilter(
        modules: modules ?? this.modules,
        state: state ?? this.state,
        query: query ?? this.query,
        userId: userId == _unset ? this.userId : userId as String?,
        userName: userName == _unset ? this.userName : userName as String?,
        customerId:
            customerId == _unset ? this.customerId : customerId as String?,
        customerName: customerName == _unset
            ? this.customerName
            : customerName as String?,
        dateFrom: dateFrom == _unset ? this.dateFrom : dateFrom as String?,
        dateTo: dateTo == _unset ? this.dateTo : dateTo as String?,
      );

  /// Panel filtrelerinin (modul, kullanici, partner, tarih) sayisi; rozet icin.
  int get panelCount =>
      (modules.isEmpty ? 0 : 1) +
      (userId == null ? 0 : 1) +
      (customerId == null ? 0 : 1) +
      (dateFrom == null && dateTo == null ? 0 : 1);

  /// Herhangi bir filtre ya da arama etkin mi ("Sonuç yok" ile "Henüz yok" ayrimi).
  bool get isFiltered => panelCount > 0 || state.isNotEmpty || query.isNotEmpty;

  /// Tarih araligi ters mi (ISO metinler sirali karsilastirilir).
  bool get dateRangeInvalid =>
      dateFrom != null && dateTo != null && dateFrom!.compareTo(dateTo!) > 0;

  Map<String, dynamic> toQuery() {
    final mods = modules.toList()..sort();
    return {
      if (mods.isNotEmpty) 'module': mods.join(','),
      if (state.isNotEmpty) 'state': state,
      if (query.trim().isNotEmpty) 'q': query.trim(),
      if (userId != null) 'user_id': userId,
      if (customerId != null) 'customer_id': customerId,
      if (dateFrom != null) 'date_from': dateFrom,
      if (dateTo != null) 'date_to': dateTo,
    };
  }
}

/// Modul anahtarlari (ekrandaki filtre sirasi).
const kActivityModules = [
  'order',
  'payment',
  'return',
  'receipt',
  'count',
  'movement',
  'visit',
  'task',
  'partner',
  'product',
  'check',
  'transfer',
];

/// Satirin acilacagi detay: modul -> hedef. Sayim/hareket/aktarim kendi
/// listelerine acilir (tek kayit detayi olmayanlar).
enum ActivityTarget {
  order,
  payment,
  returnRecord,
  receipt,
  count,
  movements,
  visit,
  task,
  partner,
  product,
  check,
  cashAccounts,
  none,
}

ActivityTarget activityTarget(String module) => switch (module) {
      'order' => ActivityTarget.order,
      'payment' => ActivityTarget.payment,
      'return' => ActivityTarget.returnRecord,
      'receipt' => ActivityTarget.receipt,
      'count' => ActivityTarget.count,
      'movement' => ActivityTarget.movements,
      'visit' => ActivityTarget.visit,
      'task' => ActivityTarget.task,
      'partner' => ActivityTarget.partner,
      'product' => ActivityTarget.product,
      'check' => ActivityTarget.check,
      'transfer' => ActivityTarget.cashAccounts,
      _ => ActivityTarget.none,
    };

/// Satir eylemleri (API bayraklari; owner degilse hepsi kapali gelir).
class ActivityActions {
  const ActivityActions(
      {this.cancel = false, this.reactivate = false, this.delete = false});
  final bool cancel;
  final bool reactivate;
  final bool delete;

  bool get any => cancel || reactivate || delete;

  factory ActivityActions.of(Map<String, dynamic> row, {required bool owner}) =>
      owner
          ? ActivityActions(
              cancel: row['can_cancel'] == true,
              reactivate: row['can_reactivate'] == true,
              delete: row['can_delete'] == true,
            )
          : const ActivityActions();
}

/// Detay sayfalarindaki yasam dongusu dugmeleri: yalniz owner, yalniz iptal
/// edilmis kayitta "Yeniden aktif et" ve "Kalıcı olarak sil".
ActivityActions detailActions({required bool owner, required String status}) =>
    owner && status == 'cancelled'
        ? const ActivityActions(reactivate: true, delete: true)
        : const ActivityActions();
