import 'package:flutter/widgets.dart';
import 'package:go_router/go_router.dart';

import '../../core/router/route_transitions.dart';
import 'presentation/survey_questions_page.dart';

/// Anket modulunun disa actigi TEK yuzey.
class SurveyRoutes {
  SurveyRoutes._();
  static const questions = '/home/survey-questions';
}

List<RouteBase> surveyRoutes() => [
      GoRoute(
        path: 'survey-questions',
        pageBuilder: (_, s) =>
            fadePage(s, const SurveyQuestionsPage(), key: 'survey-questions'),
      ),
    ];

extension SurveyNav on BuildContext {
  void goSurveyQuestions() => go(SurveyRoutes.questions);
}
