import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';

/// Yerlesim testleri icin sahte HTTP katmani. `sl<DioClient>()` uzerinden
/// calisan (repository parametresi almayan) sayfalar bununla pompalanir.
///
/// Rotalar sirayla denenir; ilk eslesen kazanir. Yol `RequestOptions.path`
/// (base URL'siz, ornegin `/customers/c1`) uzerinden eslesir. Eslesmeyen
/// istek [unmatched]'e yazilir ve 404 doner (sayfa hata durumunu cizer).
class FakeApi implements HttpClientAdapter {
  FakeApi([List<FakeRoute>? routes]) : routes = [...?routes];

  final List<FakeRoute> routes;
  final List<String> unmatched = [];
  final List<String> requests = [];

  /// GET (ya da [method]) + yol deseni icin yanit ekler. [pattern] tam yolu
  /// eslemelidir (`^...$` otomatik eklenir); `:id` gibi parcalar icin `[^/]+`.
  FakeApi on(String pattern, Object? data,
      {String method = 'GET', Map<String, dynamic>? meta}) {
    routes.add(FakeRoute(method, RegExp('^$pattern\$'), (_) => data, meta));
    return this;
  }

  /// Istege gore yanit (sorgu parametresine bakan uclar icin).
  FakeApi onWith(String pattern, Object? Function(RequestOptions o) handler,
      {String method = 'GET', Map<String, dynamic>? meta}) {
    routes.add(FakeRoute(method, RegExp('^$pattern\$'), handler, meta));
    return this;
  }

  @override
  Future<ResponseBody> fetch(RequestOptions o, Stream<Uint8List>? requestStream,
      Future<void>? cancelFuture) async {
    final path = Uri.parse(o.path).path;
    final key = '${o.method} $path';
    requests.add(key);
    for (final r in routes) {
      if (r.method != o.method && r.method != '*') continue;
      if (!r.pattern.hasMatch(path)) continue;
      final data = r.handler(o);
      final meta = r.meta ??
          (data is List
              ? {'total': data.length, 'page': 1, 'limit': 20}
              : const <String, dynamic>{});
      return _json({'success': true, 'data': data, 'meta': meta}, 200);
    }
    unmatched.add(key);
    return _json({'success': false, 'error': 'not found'}, 404);
  }

  static ResponseBody _json(Object body, int status) =>
      ResponseBody.fromString(jsonEncode(body), status, headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      });

  @override
  void close({bool force = false}) {}
}

class FakeRoute {
  FakeRoute(this.method, this.pattern, this.handler, this.meta);
  final String method;
  final RegExp pattern;
  final Object? Function(RequestOptions o) handler;
  final Map<String, dynamic>? meta;
}
