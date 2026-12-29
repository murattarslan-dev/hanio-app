import 'package:bloc/bloc.dart';

import '../data/speech_input.dart';

enum DictationPhase { off, starting, listening, paused, failed }

class DictationState {
  const DictationState(
      {this.supported = false,
      this.phase = DictationPhase.off,
      this.text = '',
      this.issue});

  /// Mikrofon dugmesi gosterilsin mi.
  final bool supported;
  final DictationPhase phase;
  final String text;
  final SpeechIssue? issue;

  bool get open => phase != DictationPhase.off;
}

/// Dinleme ekrani. Metin kendiliginden GONDERILMEZ: tanima bitince [paused]
/// olur, kullanici gonderir, devam eder ya da vazgecer.
class DictationCubit extends Cubit<DictationState> {
  DictationCubit(this._input) : super(const DictationState());

  final SpeechInput _input;

  Future<void> load() async {
    final ok = await _input.supported();
    if (!isClosed) _set(state.phase, supported: ok);
  }

  Future<void> start() => _listen('');

  /// Duraklayan dinlemeye ekleyerek devam eder.
  Future<void> resume() => _listen(state.text);

  Future<void> _listen(String base) async {
    if (state.phase == DictationPhase.starting ||
        state.phase == DictationPhase.listening) {
      return;
    }
    String joined(String words) =>
        [base, words.trim()].where((t) => t.isNotEmpty).join(' ');
    _set(DictationPhase.starting, text: base);
    await _input.start(
      onText: (words) => _set(DictationPhase.listening, text: joined(words)),
      onEnd: () => _set(DictationPhase.paused),
      onIssue: (i) => _set(DictationPhase.failed, issue: i),
    );
    if (!isClosed && state.phase == DictationPhase.starting) {
      _set(DictationPhase.listening);
    }
  }

  /// Uygulama arka plana gecti: mikrofon kapanir, metin durur.
  void pause() {
    if (state.phase != DictationPhase.starting &&
        state.phase != DictationPhase.listening) {
      return;
    }
    _input.cancel();
    _set(DictationPhase.paused);
  }

  /// Dinlemeyi kapatir ve ekrandaki metni verir ("Gönder" / "Vazgeç").
  String finish() {
    final text = state.text;
    if (state.open) _input.cancel();
    _set(DictationPhase.off, text: '');
    return text;
  }

  void _set(DictationPhase phase,
      {String? text, SpeechIssue? issue, bool? supported}) {
    if (isClosed) return;
    emit(DictationState(
        supported: supported ?? state.supported,
        phase: phase,
        text: text ?? state.text,
        issue: issue));
  }

  @override
  Future<void> close() {
    if (state.open) _input.cancel();
    return super.close();
  }
}
