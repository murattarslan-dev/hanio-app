import 'dart:typed_data';

import 'package:dio/dio.dart';

import '../di/locator.dart';
import '../utils/external_url.dart';
import 'dio_client.dart';

/// Ozel dosyalar (cek fotografi, imzali belge, gorev eki) herkese acik
/// bucket'ta degil, API'nin `/api/v1/files/<key>` tabaninda durur ve yalniz
/// sirketin oturumuyla okunur. Tarayicidaki <img> ve harici PDF acici
/// Authorization header'i tasiyamadigi icin uygulama once `POST /files/link`
/// ile 10 dakikalik `?t=` linki alir; link suresi dolunca ([FileLinkCache])
/// yeniden ister. Kayitlardaki URL hic degismez, degisen yalniz gecici link.
class FileLinks {
  FileLinks({Dio? dio, Dio? download, DateTime Function()? now})
      : _dio = dio,
        _download = download,
        _cache = FileLinkCache(now: now);

  static FileLinks? _instance;

  /// Uygulama geneli tek ornek (DioClient locator'dan).
  static FileLinks get instance => _instance ??= FileLinks();

  final Dio? _dio;
  final Dio? _download;
  final FileLinkCache _cache;

  Dio get _client => _dio ?? sl<DioClient>().dio;

  /// Icerik indirme: oturum basligi eklemeyen istemci (gecici link yeter;
  /// access token dosya adresine gitmez).
  Dio get _downloader => _download ?? sl<DioClient>().public;

  /// URL ozel dosya tabaninda mi? (API_PUBLIC_URL/api/v1/files/...)
  static bool isPrivate(String url) => url.contains('/api/v1/files/');

  /// Gosterilebilir/acilabilir adres: ozel degilse ayni URL, ozelse gecerli
  /// bir link (onbellekten ya da API'den).
  Future<String> resolve(String url) async {
    if (!isPrivate(url)) return url;
    final cached = _cache.get(url);
    if (cached != null) return cached;
    final resp = await _client.post('/files/link', data: {'url': url});
    final data = resp.data['data'] as Map;
    final signed = data['url'] as String;
    final ttl = (data['expires_in'] as num?)?.toInt() ?? 600;
    _cache.put(url, signed, Duration(seconds: ttl));
    return signed;
  }

  /// Dosyanin icerigi (uygulama icinde onizleme / paylasim icin). Ozel
  /// dosya gecici linkle indirilir; link reddedilirse (suresi dolmus)
  /// onbellekten dusulup bir kez yenilenir. Yalniz http(s) adresler.
  Future<Uint8List> bytes(String url) async {
    if (safeExternalUri(url) == null) {
      throw ArgumentError('gecersiz dosya adresi');
    }
    Future<Uint8List> fetch() async {
      final target = await resolve(url);
      final r = await _downloader.get<List<int>>(target,
          options: Options(
              responseType: ResponseType.bytes,
              receiveTimeout: const Duration(seconds: 60)));
      return Uint8List.fromList(r.data ?? const <int>[]);
    }

    try {
      return await fetch();
    } on DioException catch (e) {
      final code = e.response?.statusCode;
      if (!isPrivate(url) || (code != 401 && code != 403)) rethrow;
      invalidate(url);
      return fetch();
    }
  }

  /// Link reddedilince (suresi dolmus) onbellekten dus; sonraki istek yeniler.
  void invalidate(String url) => _cache.remove(url);
}

/// Link onbellegi: sure dolmadan [safety] kadar once gecersiz sayar ki
/// uzun yuklemelerde link ortada bitmesin.
class FileLinkCache {
  FileLinkCache(
      {DateTime Function()? now, this.safety = const Duration(seconds: 60)})
      : _now = now ?? DateTime.now;

  final DateTime Function() _now;
  final Duration safety;
  final Map<String, ({String url, DateTime expiresAt})> _items = {};

  String? get(String key) {
    final e = _items[key];
    if (e == null) return null;
    if (!_now().add(safety).isBefore(e.expiresAt)) {
      _items.remove(key);
      return null;
    }
    return e.url;
  }

  void put(String key, String url, Duration ttl) =>
      _items[key] = (url: url, expiresAt: _now().add(ttl));

  void remove(String key) => _items.remove(key);
}

/// Kayittaki dosya URL'ini (ozelse gecici linke cevirip) disarida acar.
Future<bool> openFileUrl(String url) async {
  final target = await FileLinks.instance.resolve(url);
  return openExternalUrl(target);
}
