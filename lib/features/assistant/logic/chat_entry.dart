import '../../../l10n/l10n.dart';
import '../data/assistant_cards.dart';
import '../data/assistant_repository.dart';
import 'assistant_failure.dart';

/// API siniri: gecmis en fazla 12 kayit.
const kAssistantHistoryMax = 12;

sealed class ChatEntry {
  const ChatEntry(this.id);
  final String id;
}

class UserEntry extends ChatEntry {
  UserEntry(this.request, {this.failure}) : super(request.requestId);

  final ChatRequest request;
  final AssistantFailure? failure;
}

class AssistantEntry extends ChatEntry {
  const AssistantEntry(super.id, this.answer, {this.partial = false});

  final ChatReply answer;

  /// Yanitin istegi (`a-<request_id>`).
  String get requestId => id.substring('a-'.length);

  /// API yaniti tamamlayamadi (502 / yarida kesildi) ama kartlardaki kayitlar olustu.
  final bool partial;

  /// Okunacak metin var mi ("Sesli oku" yalniz o zaman).
  bool get readable =>
      !partial && (answer.speech.isNotEmpty || answer.reply.isNotEmpty);
}

/// Yanit tamamlanamadi ama [cards]'taki kayitlar olustu.
AssistantEntry partialAnswer(String requestId, List<AssistantCard> cards) =>
    AssistantEntry(
        'a-$requestId',
        ChatReply(
            reply: l10nCurrent.assistantPartialFailure,
            speech: '',
            speechFull: '',
            cards: cards),
        partial: true);

/// Modele giden onceki konusma, duz metin. Yanitlanmamis mesajlar gitmez; olusan
/// ya da sonradan geri alinan kayitlarin kodu eklenir (asistan bilsin).
List<ChatTurn> chatHistory(List<ChatEntry> entries) {
  final l = l10nCurrent;
  final out = <ChatTurn>[];
  for (final e in entries) {
    switch (e) {
      case UserEntry(:final request, failure: null):
        out.add(
            (user: true, text: request.message, selection: request.selection));
      case UserEntry():
        break;
      case AssistantEntry(:final answer, :final partial):
        final records = answer.cards.whereType<RecordCard>();
        final undone = records.where((c) => c.gone).map((c) => c.code);
        final text = [
          answer.reply,
          if (partial)
            l.assistantHistoryRecords(records.map((c) => c.code).join(', ')),
          if (undone.isNotEmpty) l.assistantHistoryUndone(undone.join(', ')),
        ].where((t) => t.isNotEmpty).join('\n');
        if (text.isNotEmpty) {
          out.add((user: false, text: text, selection: null));
        }
    }
  }
  return out.length <= kAssistantHistoryMax
      ? out
      : out.sublist(out.length - kAssistantHistoryMax);
}

/// Onay kartlarinin yeni durumlari; ayni kart birden cok yanitta olabilir.
List<ChatEntry> withConfirmations(
        List<ChatEntry> entries, Map<String, ConfirmStatus> changed) =>
    changed.isEmpty
        ? entries
        : mapCards(
            entries,
            (c) => c is ConfirmCard && changed.containsKey(c.id)
                ? c.withStatus(changed[c.id]!)
                : c);

List<ChatEntry> mapCards(
        List<ChatEntry> entries, AssistantCard Function(AssistantCard) f) =>
    [
      for (final e in entries)
        e is AssistantEntry
            ? AssistantEntry(
                e.id, e.answer.withCards([...e.answer.cards.map(f)]),
                partial: e.partial)
            : e,
    ];

/// Ekranin sonunda onay bekleyen kart; ardindan yanitsiz bir mesaj varsa null
/// (yazilan "tamam"in neyi onayladigi belli degil).
String? seenConfirmation(List<ChatEntry> entries) =>
    switch (entries.lastOrNull) {
      AssistantEntry(:final answer) when answer.awaiting == Awaiting.confirm =>
        answer.cards
            .whereType<ConfirmCard>()
            .where((c) => c.status == ConfirmStatus.pending)
            .lastOrNull
            ?.id,
      _ => null,
    };

/// Yeni sohbet baslatilirsa yarim kalacak is.
enum UnfinishedWork {
  /// Kullanicinin onayini bekleyen bir islem var.
  confirm,

  /// Asistan soru sordu ya da secim istedi (API `awaiting`).
  awaiting,

  /// Son mesaj yanitsiz, hatali ya da yarida kalmis.
  unanswered,

  /// Mesaj alaninda gonderilmemis metin var.
  draft,
}

UnfinishedWork? unfinishedWork(List<ChatEntry> entries, String draft) =>
    switch (entries.lastOrNull) {
      UserEntry() || AssistantEntry(partial: true) => UnfinishedWork.unanswered,
      AssistantEntry(:final answer) when answer.awaiting == Awaiting.confirm =>
        UnfinishedWork.confirm,
      AssistantEntry(:final answer) when answer.awaiting != null =>
        UnfinishedWork.awaiting,
      _ => draft.trim().isEmpty ? null : UnfinishedWork.draft,
    };
