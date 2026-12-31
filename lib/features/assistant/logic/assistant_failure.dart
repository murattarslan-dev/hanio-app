import 'package:dio/dio.dart';

import '../../../l10n/l10n.dart';
import '../data/assistant_cards.dart';
import '../data/assistant_repository.dart';

/// Yanitlanamayan mesajin nedeni (API hata kodu ya da baglanti).
enum AssistantFailure {
  network,
  inProgress,
  interrupted,
  unavailable,
  rateLimited,
  monthlyLimit,
  disabled,
  invalid,
  session,
  failed;

  /// "Tekrar dene" ayni `request_id` ile gonderir. [interrupted] API'de bir
  /// daha islenmez: kullanici once kayitlara bakmali.
  bool get retryable => switch (this) {
        network || inProgress || unavailable || rateLimited || failed => true,
        interrupted || monthlyLimit || disabled || invalid || session => false,
      };

  String message(AppLocalizations l) => switch (this) {
        network => l.assistantErrorNetwork,
        inProgress => l.assistantErrorInProgress,
        interrupted => l.assistantErrorInterrupted,
        unavailable => l.assistantErrorUnavailable,
        rateLimited => l.assistantErrorRateLimited,
        monthlyLimit => l.assistantErrorMonthlyLimit,
        disabled => l.assistantErrorDisabled,
        invalid => l.assistantErrorInvalid,
        session => l.assistantErrorSession,
        failed => l.assistantErrorFailed,
      };
}

Map<String, dynamic> _errorOf(Object e) {
  final body = e is DioException ? e.response?.data : null;
  final err = body is Map ? body['error'] : null;
  return err is Map ? Map<String, dynamic>.from(err) : const {};
}

AssistantFailure assistantFailureOf(Object e) {
  if (e is! DioException) return AssistantFailure.failed;
  final status = e.response?.statusCode;
  // Yanit yok: istek API'ye ulasmis olabilir de olmayabilir de.
  if (status == null) return AssistantFailure.network;
  return assistantFailureOfCode(_errorOf(e)['code']) ??
      switch (status) {
        400 || 413 || 422 => AssistantFailure.invalid,
        401 => AssistantFailure.session,
        429 => AssistantFailure.rateLimited,
        // Uc henuz yok (eski API) ya da gecici olarak ayakta degil.
        404 || 503 => AssistantFailure.unavailable,
        _ => AssistantFailure.failed,
      };
}

/// API hata kodu (yanitta ya da sunucudaki sohbette); taninmiyorsa null.
AssistantFailure? assistantFailureOfCode(Object? code) => switch (code) {
      'request_in_progress' => AssistantFailure.inProgress,
      'request_interrupted' => AssistantFailure.interrupted,
      'assistant_unavailable' => AssistantFailure.unavailable,
      'rate_limited' => AssistantFailure.rateLimited,
      'monthly_limit' => AssistantFailure.monthlyLimit,
      'assistant_disabled' => AssistantFailure.disabled,
      'assistant_failed' => AssistantFailure.failed,
      _ => null,
    };

/// Uc bu API surumunde yok.
bool isMissingEndpoint(Object e) =>
    e is DioException && e.response?.statusCode == 404;

/// Hatayla gelen sohbet durumu (`error.details.conversation`).
ConversationInfo failureConversation(Object e) {
  final details = _errorOf(e)['details'];
  return conversationInfoOf(details is Map ? details['conversation'] : null);
}

/// `assistant_failed` ve `request_interrupted`: yanit tamamlanamasa da olustugu
/// bilinen kayitlar.
List<AssistantCard> failureCards(Object e) {
  final details = _errorOf(e)['details'];
  return AssistantCard.parseAll(details is Map ? details['cards'] : null);
}
