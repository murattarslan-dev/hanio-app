import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart' show PlatformException;
import 'package:speech_to_text/speech_to_text.dart';

enum SpeechIssue { denied, unsupported, network, language, other }

/// Konusmayi metne ceviren girdi; testlerde sahtesi verilir.
abstract class SpeechInput {
  /// Mikrofon dugmesi gosterilsin mi. Izin SORMAZ.
  Future<bool> supported();

  /// Dinlemeyi baslatir; mikrofon izni ilk kez burada istenir. [onText] o ana
  /// kadarki tum metni verir. Dinleme bitince [onEnd] ya da [onIssue] bir kez
  /// cagrilir; [cancel]'dan sonra hicbiri cagrilmaz.
  Future<void> start(
      {required ValueChanged<String> onText,
      required VoidCallback onEnd,
      required ValueChanged<SpeechIssue> onIssue});

  Future<void> cancel();
}

/// Telefonun / tarayicinin kendi konusma tanimasi, Turkce.
class DeviceSpeechInput implements SpeechInput {
  final _stt = SpeechToText();

  // Eski dinlemenin gec gelen olaylari yenisine karismasin.
  int _run = 0;

  @override
  Future<bool> supported() async {
    // Web'de "izin" sorgusu yalniz tarayici destegine bakar, soru acmaz.
    if (kIsWeb) return _stt.hasPermission;
    return defaultTargetPlatform == TargetPlatform.android;
  }

  @override
  Future<void> start(
      {required ValueChanged<String> onText,
      required VoidCallback onEnd,
      required ValueChanged<SpeechIssue> onIssue}) async {
    final run = ++_run;
    void once(VoidCallback f) {
      if (run != _run) return;
      _run++;
      f();
    }

    try {
      // Bluetooth kapali: acik olsaydi eklenti "yakindaki cihazlar" iznini de
      // isterdi.
      final ok =
          await _stt.initialize(options: [SpeechToText.androidNoBluetooth]);
      if (run != _run) return;
      if (!ok) {
        return once(() =>
            onIssue(kIsWeb ? SpeechIssue.unsupported : SpeechIssue.denied));
      }
      // Dinleyiciler her dinlemede yenilenir (initialize ilkini saklar).
      _stt.errorListener = (e) {
        final issue = speechIssueOf(e.errorMsg);
        once(() => issue == null ? onEnd() : onIssue(issue));
      };
      _stt.statusListener = (s) {
        if (s == SpeechToText.doneStatus) once(onEnd);
      };
      await _stt.listen(
        onResult: (r) {
          if (run == _run) onText(r.recognizedWords);
        },
        listenOptions: SpeechListenOptions(
          // BCP 47: web'e oldugu gibi, Android'e de bu bicimde gider.
          localeId: 'tr-TR',
          listenMode: ListenMode.dictation,
          partialResults: true,
          cancelOnError: true,
          pauseFor: const Duration(seconds: 5),
          listenFor: const Duration(seconds: 60),
        ),
      );
    } on PlatformException catch (e) {
      debugPrint('[asistan] konusma tanima acilamadi: ${e.code}');
      once(() => onIssue(SpeechIssue.unsupported));
    } catch (e) {
      debugPrint('[asistan] dinleme baslamadi: $e');
      once(() => onIssue(SpeechIssue.other));
    }
  }

  @override
  Future<void> cancel() async {
    _run++;
    await _stt.cancel();
  }
}

/// Android (`error_...`) ve web (SpeechRecognitionErrorEvent.error) kodlari.
/// null: hata degil, yalniz ses duyulmadi / dinleme bitti.
SpeechIssue? speechIssueOf(String code) => switch (code) {
      'error_no_match' ||
      'error_speech_timeout' ||
      'no-speech' ||
      'aborted' =>
        null,
      'error_permission' || 'not-allowed' => SpeechIssue.denied,
      'error_network' ||
      'error_network_timeout' ||
      'network' =>
        SpeechIssue.network,
      'error_language_not_supported' ||
      'error_language_unavailable' ||
      'language-not-supported' =>
        SpeechIssue.language,
      'not supported' ||
      'speech_not_supported' ||
      'service-not-allowed' =>
        SpeechIssue.unsupported,
      _ => SpeechIssue.other,
    };
