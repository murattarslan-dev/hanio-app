import 'package:material_ui/material_ui.dart';
import 'package:hanio_app/core/theme/app_theme.dart';
import 'package:hanio_app/features/assistant/logic/icon_motion.dart';
import 'package:hanio_app/features/assistant/presentation/widgets/assistant_icon.dart';
import 'package:widgetbook/widgetbook.dart';

import '../support/sample.dart';

const _names = {
  AssistantMood.idle: 'Hazır',
  AssistantMood.listening: 'Dinliyor',
  AssistantMood.thinking: 'Düşünüyor',
  AssistantMood.speaking: 'Konuşuyor',
};

/// Asistan modulunun ortak ikonu (`assistant_icon.dart`).
List<WidgetbookNode> assistantComponents() => [
  WidgetbookComponent(
    name: 'AssistantIcon',
    useCases: [
      for (final MapEntry(key: mood, value: name) in _names.entries)
        WidgetbookUseCase(
          name: name,
          builder: (context) => CatalogPage(
            note:
                'Azaltılmış harekette durur; boştayken göz kırpmalar arasında '
                'kare çizmez.',
            children: [
              Center(
                child: AssistantIcon(
                  mood: mood,
                  size: context.knobs.double.slider(
                    label: 'Boyut',
                    initialValue: 112,
                    min: 24,
                    max: 128,
                  ),
                ),
              ),
              ColoredBox(
                color: context.palette.primary,
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Center(child: AssistantIcon(mood: mood, onBand: true)),
                ),
              ),
            ],
          ),
        ),
    ],
  ),
];
