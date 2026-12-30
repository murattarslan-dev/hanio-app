import '../data/assistant_repository.dart';
import 'assistant_failure.dart';
import 'chat_entry.dart';

/// Sunucudaki sohbetin ekrandaki satirlari. Yanitlanamayan mesajin istegi ayni
/// `request_id` ve o ana kadarki konusmayla kurulur: "Tekrar dene" ikinci kayit
/// acmaz.
List<ChatEntry> savedEntries(SavedConversation c) {
  final out = <ChatEntry>[];
  for (final m in c.messages) {
    final request = ChatRequest(
        requestId: m.requestId,
        conversationId: c.id,
        message: m.message,
        voice: m.voice,
        history: chatHistory(out),
        selection: m.selection,
        decision: m.decision);
    final cards = m.answer.cards;
    out.addAll(switch (m.state) {
      SavedState.running => [UserEntry(request)],
      SavedState.done => [
          UserEntry(request),
          AssistantEntry('a-${m.requestId}', m.answer),
        ],
      SavedState.partial when cards.isNotEmpty => [
          UserEntry(request),
          partialAnswer(m.requestId, cards),
        ],
      SavedState.partial => [
          UserEntry(request, failure: AssistantFailure.interrupted),
        ],
      SavedState.failed => [
          UserEntry(request,
              failure: assistantFailureOfCode(m.errorCode) ??
                  AssistantFailure.failed),
        ],
    });
  }
  return out;
}

String _requestOf(ChatEntry e) =>
    e is AssistantEntry ? e.id.substring('a-'.length) : e.id;

/// Ayni sohbetin sunucudaki ([saved]) ve ekrandaki ([local]) hali: sunucu
/// gecerlidir. Yalniz sunucuya hic ulasmamis (hatali) mesajlar yerinde kalir;
/// sunucunun dondurmedigi yanitlanmis satirlar biten sohbettendir, gider.
List<ChatEntry> mergeEntries(List<ChatEntry> saved, List<ChatEntry> local) {
  final out = [...saved];
  final known = {for (final e in saved) _requestOf(e)};
  var at = 0;
  for (final e in local) {
    final id = _requestOf(e);
    if (known.contains(id)) {
      at = out.lastIndexWhere((x) => _requestOf(x) == id) + 1;
    } else if (e is UserEntry &&
        e.failure != null &&
        (at > 0 || e == local.last)) {
      if (at == 0) at = out.length;
      out.insert(at++, e);
    }
  }
  return out;
}
