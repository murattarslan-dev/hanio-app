import 'dart:js_interop';

import 'package:web/web.dart' as web;

/// Sayfadaki <video> ogelerine bagli kamera akislarinin tum izlerini durdurur.
///
/// mobile_scanner 7.4.x web'de stop()/dispose() akisa olan referansi birakir
/// ama izleri (track.stop) durdurmaz: tarama penceresi kapansa da kamera
/// (ve tarayicinin kamera gostergesi) acik kalir. Uygulamada video yalniz
/// barkod okuyucuda kullanildigindan tum video akislarini birakmak guvenli.
void releaseCameraStreams() {
  final videos = web.document.querySelectorAll('video');
  for (var i = 0; i < videos.length; i++) {
    final node = videos.item(i);
    if (node == null) continue;
    final video = node as web.HTMLVideoElement;
    final src = video.srcObject;
    if (src == null) continue;
    final stream = src as web.MediaStream;
    final tracks = stream.getTracks().toDart;
    for (final t in tracks) {
      t.stop();
    }
    video.srcObject = null;
  }
}
