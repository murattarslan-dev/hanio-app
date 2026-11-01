/// Tahsilat listesi filtresi (sunucuda uygulanir; bkz. GET /payments).
class PaymentFilter {
  const PaymentFilter({
    this.q = '',
    this.direction,
    this.method,
    this.status,
    this.from,
    this.to,
    this.unallocated = false,
    this.accountId,
    this.userId,
    this.expenseKind,
    this.category,
    this.employeeId,
    this.employeeName,
    this.taxType,
    this.period,
  });

  /// Kod / cari adi / referans no.
  final String q;

  /// in | out
  final String? direction;
  final String? method;

  /// cleared | cancelled | bounced
  final String? status;
  final DateTime? from;
  final DateTime? to;

  /// Yalniz acikta (siparise baglanmamis) tutari olanlar.
  final bool unallocated;
  final String? accountId;
  final String? userId;

  /// expense | payroll | tax | any (tum giderler) | none.
  final String? expenseKind;

  /// Gider/gelir kategorisi (buyuk/kucuk harf duyarsiz, sunucuda).
  final String? category;

  /// Maas: personel (kullanici id); ad yalniz etikette gosterilir.
  final String? employeeId;
  final String? employeeName;

  /// Vergi/SGK: tur ve donem ("2026-10").
  final String? taxType;
  final String? period;

  static String _day(DateTime d) =>
      '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  Map<String, dynamic> query() => {
        if (q.trim().isNotEmpty) 'q': q.trim(),
        if (direction != null) 'direction': direction,
        if (method != null) 'method': method,
        if (status != null) 'status': status,
        if (from != null) 'from': _day(from!),
        if (to != null) 'to': _day(to!),
        if (unallocated) 'unallocated': '1',
        if (accountId != null) 'account_id': accountId,
        if (userId != null) 'user_id': userId,
        if (expenseKind != null) 'expense_kind': expenseKind,
        if ((category ?? '').trim().isNotEmpty) 'category': category!.trim(),
        if (employeeId != null) 'employee_id': employeeId,
        if (taxType != null) 'tax_type': taxType,
        if (period != null) 'period': period,
      };

  /// Arama disindaki aktif filtre sayisi (filtre dugmesindeki rozet).
  int get activeCount => [
        direction,
        method,
        status,
        from ?? to,
        unallocated ? true : null,
        accountId,
        userId,
        expenseKind == 'any' ? null : expenseKind,
        (category ?? '').trim().isEmpty ? null : category,
        employeeId,
        taxType,
        period,
      ].where((e) => e != null).length;

  PaymentFilter copyWith({
    String? q,
    String? Function()? direction,
    String? Function()? method,
    String? Function()? status,
    DateTime? Function()? from,
    DateTime? Function()? to,
    bool? unallocated,
    String? Function()? accountId,
    String? Function()? userId,
    String? Function()? expenseKind,
    String? Function()? category,
    String? Function()? employeeId,
    String? Function()? employeeName,
    String? Function()? taxType,
    String? Function()? period,
  }) =>
      PaymentFilter(
        q: q ?? this.q,
        direction: direction != null ? direction() : this.direction,
        method: method != null ? method() : this.method,
        status: status != null ? status() : this.status,
        from: from != null ? from() : this.from,
        to: to != null ? to() : this.to,
        unallocated: unallocated ?? this.unallocated,
        accountId: accountId != null ? accountId() : this.accountId,
        userId: userId != null ? userId() : this.userId,
        expenseKind: expenseKind != null ? expenseKind() : this.expenseKind,
        category: category != null ? category() : this.category,
        employeeId: employeeId != null ? employeeId() : this.employeeId,
        employeeName: employeeName != null ? employeeName() : this.employeeName,
        taxType: taxType != null ? taxType() : this.taxType,
        period: period != null ? period() : this.period,
      );

  /// Rota sorgusundan (PaymentRoutes.listFiltered) filtre.
  static PaymentFilter fromQuery(Map<String, String> q) {
    String? v(String k) => (q[k] ?? '').trim().isEmpty ? null : q[k]!.trim();
    return PaymentFilter(
      direction: v('direction'),
      expenseKind: v('kind'),
      category: v('category'),
      employeeId: v('employee'),
      employeeName: v('employee_name'),
      taxType: v('tax'),
      period: v('period'),
    );
  }

  /// Bugunun kayitlari (gun sonu).
  static PaymentFilter today(DateTime now) {
    final d = DateTime(now.year, now.month, now.day);
    return PaymentFilter(from: d, to: d);
  }

  @override
  bool operator ==(Object other) =>
      other is PaymentFilter && _key == other._key;

  @override
  int get hashCode => _key.hashCode;

  String get _key => query().toString();
}
