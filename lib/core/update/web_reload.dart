// Web'de onbellek temizleyip yeniden yukleme. Mobilde no-op.
export 'web_reload_stub.dart'
    if (dart.library.js_interop) 'web_reload_web.dart';
