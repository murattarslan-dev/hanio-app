// Kamera akisini zorla birakma. Yalniz web'de is yapar; mobilde
// mobile_scanner controller'in stop()'u kamerayi zaten kapatir.
export 'camera_release_stub.dart'
    if (dart.library.js_interop) 'camera_release_web.dart';
