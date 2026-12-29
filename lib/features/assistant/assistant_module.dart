import 'package:flutter/widgets.dart';
import 'package:go_router/go_router.dart';

import '../../core/router/route_transitions.dart';
import 'presentation/assistant_page.dart';

// Kabuktaki (hub, ust bant) hareketli dugme.
export 'presentation/widgets/assistant_icon.dart' show AssistantIcon;

/// Uygulama ici asistan modulunun disa actigi TEK yuzey.
class AssistantRoutes {
  AssistantRoutes._();
  static const chat = '/home/assistant';
}

List<RouteBase> assistantRoutes() => [
      GoRoute(
        path: 'assistant',
        pageBuilder: (_, s) =>
            fadePage(s, const AssistantPage(), key: 'assistant'),
      ),
    ];

extension AssistantNav on BuildContext {
  void goAssistant() => go(AssistantRoutes.chat);
}
