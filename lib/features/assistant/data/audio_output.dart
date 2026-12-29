import 'dart:async';
import 'dart:typed_data';

import 'package:audioplayers/audioplayers.dart';

/// Bellekteki sesi calan cikis; testlerde sahtesi verilir.
abstract class AudioOutput {
  /// Ses bitince ya da [stop] ile kesilince tamamlanir; calinamazsa hata verir.
  Future<void> play(Uint8List mp3);
  Future<void> stop();
}

class DeviceAudioOutput implements AudioOutput {
  // Ilk calmaya kadar oynatici acilmaz (uygulama acilisini etkilemesin).
  AudioPlayer? _player;
  Completer<void>? _done;

  @override
  Future<void> play(Uint8List mp3) async {
    await stop();
    final player = _player ??= AudioPlayer();
    final done = _done = Completer<void>();
    void finish([Object? error]) {
      if (done.isCompleted) return;
      error == null ? done.complete() : done.completeError(error);
    }

    final sub = player.onPlayerComplete
        .listen((_) => finish(), onError: (Object e) => finish(e));
    try {
      await player.play(BytesSource(mp3, mimeType: 'audio/mpeg'));
      // Hazirlanirken [stop] geldiyse calmaya baslamasin.
      if (done.isCompleted) await player.stop();
      await done.future;
    } finally {
      await sub.cancel();
    }
  }

  @override
  Future<void> stop() async {
    final done = _done;
    _done = null;
    if (done != null && !done.isCompleted) done.complete();
    await _player?.stop();
  }
}
