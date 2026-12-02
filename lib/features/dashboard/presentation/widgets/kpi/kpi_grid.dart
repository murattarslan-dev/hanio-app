import 'package:material_ui/material_ui.dart';

import '../../../../../core/theme/app_theme.dart';
import '../../../../../l10n/l10n.dart';
import '../../../logic/kpi_layout.dart';
import 'kpi_catalog.dart';
import 'kpi_def.dart';

/// Izgara olculeri: genislige gore sutun sayisi + hucre yuksekligi.
/// Dar ekranda 2 sutun; genis ekranda hucre en az [_minWideCell] olacak kadar
/// sutun. (Kartlarin tasma testi bu sinirlarla yapilir: kpi_cards_render_test.)
const _minWideCell = 230.0;

({int cols, double cellH, double gap}) kpiGridMetrics(double width) {
  if (width < 640) return (cols: 2, cellH: 156, gap: 12);
  const gap = 16.0;
  final cols = ((width + gap) / (_minWideCell + gap)).floor().clamp(2, 6);
  return (cols: cols, cellH: 160, gap: gap);
}

/// KPI kartlarini duzene gore yerlestirir. Duzenleme modunda kartlar
/// surukle-birak ile yer degistirir, boyutlanir ve kaldirilir.
class KpiGrid extends StatelessWidget {
  const KpiGrid({
    super.key,
    required this.layout,
    required this.metric,
    required this.period,
    required this.loading,
    this.editing = false,
    this.onMove,
    this.onRemove,
    this.onResize,
  });

  final List<KpiSlot> layout;
  final Map<String, dynamic>? Function(String id) metric;
  final String period;
  final bool loading;
  final bool editing;
  final void Function(int from, int to)? onMove;
  final void Function(String id)? onRemove;
  final void Function(String id)? onResize;

  @override
  Widget build(BuildContext context) {
    final slots = [
      for (final s in layout)
        if (kKpiById.containsKey(s.id)) s
    ];
    return LayoutBuilder(builder: (context, c) {
      final m = kpiGridMetrics(c.maxWidth);
      final cellW = (c.maxWidth - m.gap * (m.cols - 1)) / m.cols;
      final placements = packKpiGrid(slots, m.cols);
      final rows = kpiGridRows(placements);
      final height = rows == 0 ? 0.0 : rows * m.cellH + (rows - 1) * m.gap;
      return AnimatedContainer(
        duration: const Duration(milliseconds: 220),
        height: height,
        child: Stack(clipBehavior: Clip.none, children: [
          for (final p in placements)
            AnimatedPositioned(
              key: ValueKey(p.slot.id),
              duration: const Duration(milliseconds: 220),
              curve: Curves.easeOutCubic,
              left: p.col * (cellW + m.gap),
              top: p.row * (m.cellH + m.gap),
              width: p.width * cellW + (p.width - 1) * m.gap,
              height: p.height * m.cellH + (p.height - 1) * m.gap,
              child: _cell(
                  context,
                  p.slot,
                  slots.indexOf(p.slot),
                  Size(p.width * cellW + (p.width - 1) * m.gap,
                      p.height * m.cellH + (p.height - 1) * m.gap)),
            ),
        ]),
      );
    });
  }

  Widget _cell(BuildContext context, KpiSlot slot, int index, Size size) {
    final def = kKpiById[slot.id]!;
    final card = KpiCardView(
      def: def,
      size: slot.size,
      data: KpiData(metric(slot.id), period: period, loading: loading),
      interactive: !editing,
    );
    if (!editing) return card;
    return _EditableCell(
      def: def,
      slot: slot,
      index: index,
      size: size,
      card: card,
      onMove: onMove,
      onRemove: onRemove,
      onResize: onResize,
    );
  }
}

class _EditableCell extends StatelessWidget {
  const _EditableCell({
    required this.def,
    required this.slot,
    required this.index,
    required this.size,
    required this.card,
    this.onMove,
    this.onRemove,
    this.onResize,
  });

  final KpiDef def;
  final KpiSlot slot;
  final int index;
  final Size size;
  final Widget card;
  final void Function(int from, int to)? onMove;
  final void Function(String id)? onRemove;
  final void Function(String id)? onResize;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final touch = Theme.of(context).platform == TargetPlatform.android ||
        Theme.of(context).platform == TargetPlatform.iOS;
    return DragTarget<int>(
      onWillAcceptWithDetails: (d) => d.data != index,
      onAcceptWithDetails: (d) => onMove?.call(d.data, index),
      builder: (context, candidate, _) {
        final hover = candidate.isNotEmpty;
        final body = AnimatedContainer(
          duration: const Duration(milliseconds: 150),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
                color: hover ? p.accent : p.primary.withValues(alpha: 0.55),
                width: 2),
          ),
          padding: const EdgeInsets.all(1),
          child: IgnorePointer(child: card),
        );
        final feedback = Material(
          color: Colors.transparent,
          child: Opacity(
              opacity: 0.88,
              child: SizedBox(
                  width: size.width, height: size.height, child: card)),
        );
        final dragChild = Opacity(opacity: 0.3, child: body);
        final draggable = touch
            ? LongPressDraggable<int>(
                data: index,
                feedback: feedback,
                childWhenDragging: dragChild,
                child: body)
            : Draggable<int>(
                data: index,
                feedback: feedback,
                childWhenDragging: dragChild,
                child: body);
        return Stack(clipBehavior: Clip.none, children: [
          Positioned.fill(
              child: MouseRegion(
                  cursor: SystemMouseCursors.grab, child: draggable)),
          Positioned(
            // Hucre icinde: Stack disina tasan kisim dokunma almaz.
            top: 4,
            right: 4,
            child: _RoundButton(
              icon: Icons.close,
              tooltip: context.l10n
                  .dashboardKpiRemoveCardTooltip(def.title(context.l10n)),
              bg: p.danger,
              onTap: () => onRemove?.call(slot.id),
            ),
          ),
          if (def.sizes.length > 1)
            Positioned(
              bottom: 4,
              right: 4,
              child: _RoundButton(
                icon: Icons.open_in_full,
                tooltip: context.l10n.dashboardKpiResizeTooltip(
                    kpiSizeLabel(context.l10n, slot.size)),
                bg: p.primary,
                onTap: () => onResize?.call(slot.id),
              ),
            ),
        ]);
      },
    );
  }
}

class _RoundButton extends StatelessWidget {
  const _RoundButton(
      {required this.icon,
      required this.tooltip,
      required this.bg,
      required this.onTap});
  final IconData icon;
  final String tooltip;
  final Color bg;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Tooltip(
        message: tooltip,
        child: Material(
          color: bg,
          shape: const CircleBorder(),
          elevation: 2,
          child: InkWell(
            customBorder: const CircleBorder(),
            onTap: onTap,
            // Dokunma hedefi 44 dp.
            child: SizedBox(
                width: 44,
                height: 44,
                child: Icon(icon, size: 18, color: context.palette.onPrimary)),
          ),
        ),
      );
}
