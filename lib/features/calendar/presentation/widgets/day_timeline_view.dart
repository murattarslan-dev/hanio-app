import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/format.dart';
import '../../../../core/widgets/hanio_ui.dart';
import '../../../../l10n/l10n.dart';
import '../../logic/day_timeline.dart';
import '../calendar_l10n.dart';
import 'event_visuals.dart';

/// Gun programi: saatli ziyaret ve gorevlerin saat cizelgesi. Solda saat
/// etiketleri, saga konumlanmis bloklar; cakisanlar yan yana. Bloga dokununca
/// kaydi acar. Olay yoksa cizilmez.
class DayTimelineView extends StatelessWidget {
  const DayTimelineView({super.key, required this.layout});
  final TimelineLayout layout;

  static const double hourHeight = 56;
  static const double labelWidth = 46;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final l = context.l10n;
    final hours = layout.lastHour - layout.firstHour;
    final height = hours * hourHeight;
    double y(int minute) => (minute - layout.firstHour * 60) / 60 * hourHeight;

    return HanioCard(
      key: const ValueKey('day-timeline'),
      padding: const EdgeInsets.fromLTRB(10, 12, 12, 12),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Padding(
          padding: const EdgeInsets.only(left: 4, bottom: 10),
          child: Text(l.calendarDayProgram, style: context.type.label),
        ),
        SizedBox(
          height: height,
          child: LayoutBuilder(builder: (context, c) {
            final area = c.maxWidth - labelWidth;
            return Stack(clipBehavior: Clip.none, children: [
              for (var h = 0; h <= hours; h++) ...[
                Positioned(
                  left: labelWidth,
                  right: 0,
                  top: h * hourHeight,
                  child: Container(height: 1, color: p.line),
                ),
                if (h < hours)
                  Positioned(
                    left: 0,
                    width: labelWidth - 6,
                    top: h * hourHeight - 7,
                    child: Text(
                      '${(layout.firstHour + h).toString().padLeft(2, '0')}:00',
                      textAlign: TextAlign.right,
                      style: context.type.micro.copyWith(color: p.ink3),
                    ),
                  ),
              ],
              for (final b in layout.blocks)
                Positioned(
                  left: labelWidth + 4 + area * b.column / b.columns,
                  width: area / b.columns - 6,
                  top: y(b.start) + 1,
                  height: (y(b.end) - y(b.start) - 2).clamp(22.0, height),
                  child: _Block(block: b),
                ),
            ]);
          }),
        ),
      ]),
    );
  }
}

class _Block extends StatelessWidget {
  const _Block({required this.block});
  final TimelineBlock block;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final e = block.event;
    final (fg, bg) = eventColors(p, e.type);
    final done = e.status == 'done';
    final time = eventTimeText(e, (d) => dayText(d));
    final title =
        e.title.isEmpty ? eventTypeLabel(context.l10n, e.type) : e.title;
    return Semantics(
      button: true,
      label: '$time $title',
      child: Material(
        color: bg,
        borderRadius: BorderRadius.circular(8),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: e.refId == null ? null : () => openEvent(context, e),
          child: Container(
            decoration: BoxDecoration(
              border: Border(left: BorderSide(color: fg, width: 3)),
            ),
            padding: const EdgeInsets.fromLTRB(6, 3, 4, 3),
            child: Text.rich(
              TextSpan(children: [
                TextSpan(
                    text: '$time ',
                    style: TextStyle(color: fg, fontWeight: FontWeight.w800)),
                TextSpan(
                  text: title,
                  style: TextStyle(
                      color: done ? p.ink3 : p.onSurface,
                      fontWeight: FontWeight.w700,
                      decoration: done ? TextDecoration.lineThrough : null),
                ),
              ]),
              maxLines: 3,
              overflow: TextOverflow.ellipsis,
              style: context.type.caption,
            ),
          ),
        ),
      ),
    );
  }
}
