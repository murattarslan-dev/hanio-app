import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/network/api_error.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/widgets/confirm_dialog.dart';
import '../../../../core/widgets/hanio_ui.dart';
import '../../../../l10n/l10n.dart';
import '../../../auth/logic/auth_cubit.dart';
import '../../data/activity_repository.dart';
import '../../logic/activity_filter.dart';
import '../../logic/activity_labels.dart';
import '../../logic/lifecycle_plan.dart';

/// Islem gecmisi eylemi (iptal / yeniden aktif / kalici silme): once API
/// onizlemesi okunur; engel varsa gerekceler gosterilir, yoksa zincir ve etkiler
/// `confirmAction` icinde listelenir. Onaylanirsa eylem tek istekte uygulanir.
/// Basarida true doner (cagiran listeyi/detayi sessizce yeniler).
Future<bool> runLifecycleAction(
  BuildContext context, {
  required String module,
  required String id,
  required String action,
  String? label,
  ActivityRepository? repository,
}) async {
  final repo = repository ?? ActivityRepository();
  final l = context.l10n;
  final name = (label ?? '').trim().isEmpty ? l.activityRecordFallback : label!;
  final LifePlan plan;
  try {
    plan = await repo.preview(module, id, action);
  } catch (e) {
    if (context.mounted) await _showFailure(context, apiErrorMessage(e));
    return false;
  }
  if (!context.mounted) return false;
  if (!plan.allowed) {
    await _showBlocked(context, plan.blockers);
    return false;
  }
  var includeDeps = plan.optional.isNotEmpty;
  final title = switch (action) {
    LifeAction.cancel => l.activityConfirmCancelTitle(name),
    LifeAction.reactivate => l.activityConfirmReactivateTitle(name),
    _ => l.activityConfirmDeleteTitle(name),
  };
  final ok = await confirmAction(
    context,
    title: title,
    confirmLabel: activityActionLabel(action),
    destructive: action != LifeAction.reactivate,
    content: StatefulBuilder(
      builder: (ctx, setState) => _PlanView(
        plan: plan,
        action: action,
        includeDeps: includeDeps,
        onIncludeDeps: (v) => setState(() => includeDeps = v),
      ),
    ),
  );
  if (!ok || !context.mounted) return false;
  try {
    await repo.apply(module, id, action, includeDependents: includeDeps);
  } on LifeBlockedException catch (e) {
    if (context.mounted) await _showBlocked(context, e.reasons);
    return false;
  } catch (e) {
    if (context.mounted) await _showFailure(context, apiErrorMessage(e));
    return false;
  }
  if (context.mounted) {
    ScaffoldMessenger.maybeOf(context)?.showSnackBar(SnackBar(
        content: Text(switch (action) {
      LifeAction.cancel => l.activityDoneCancel,
      LifeAction.reactivate => l.activityDoneReactivate,
      _ => l.activityDoneDelete,
    })));
  }
  return true;
}

Future<void> _showBlocked(BuildContext context, List<LifeLine> reasons) {
  final l = context.l10n;
  return showDialog<void>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(l.activityBlockedTitle),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (final r in reasons)
              _Bullet(text: r.message, icon: Icons.block, danger: true),
          ],
        ),
      ),
      actions: [
        TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(l.activityBlockedClose)),
      ],
    ),
  );
}

Future<void> _showFailure(BuildContext context, String message) {
  final l = context.l10n;
  return showDialog<void>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(l.activityFailedTitle),
      content: Text(message),
      actions: [
        TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(l.activityBlockedClose)),
      ],
    ),
  );
}

class _PlanView extends StatelessWidget {
  const _PlanView({
    required this.plan,
    required this.action,
    required this.includeDeps,
    required this.onIncludeDeps,
  });
  final LifePlan plan;
  final String action;
  final bool includeDeps;
  final ValueChanged<bool> onIncludeDeps;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final p = context.palette;
    Widget label(String t) => Padding(
          padding: const EdgeInsets.only(top: 12, bottom: 6),
          child: Text(t,
              style: context.type.label
                  .copyWith(fontWeight: FontWeight.w800, color: p.ink2)),
        );
    return SingleChildScrollView(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            switch (action) {
              LifeAction.cancel => l.activityCancelHint,
              LifeAction.reactivate => l.activityReactivateHint,
              _ => l.activityDeleteWarning,
            },
            style: context.type.bodySm.copyWith(
                color: action == LifeAction.delete ? p.danger : p.ink2,
                fontWeight: action == LifeAction.delete
                    ? FontWeight.w700
                    : FontWeight.w400),
          ),
          if (plan.chain.isNotEmpty) ...[
            label(l.activityChainTitle),
            for (final e in plan.chain)
              _Bullet(text: e.message, icon: Icons.link),
          ],
          if (plan.sideEffects.isNotEmpty) ...[
            label(l.activityEffectsTitle),
            for (final e in plan.sideEffects)
              _Bullet(text: e.message, icon: Icons.arrow_right),
          ],
          if (plan.notes.isNotEmpty) ...[
            label(l.activityNotesTitle),
            for (final n in plan.notes)
              _Bullet(text: n.message, icon: Icons.info_outline),
          ],
          if (plan.optional.isNotEmpty)
            Material(
              type: MaterialType.transparency,
              child: CheckboxListTile(
                contentPadding: EdgeInsets.zero,
                controlAffinity: ListTileControlAffinity.leading,
                value: includeDeps,
                onChanged: (v) => onIncludeDeps(v ?? false),
                title: Text(l.activityIncludeDependents,
                    style: context.type.bodySm),
                subtitle: Text(plan.optional.map((r) => r.label).join(', '),
                    style: context.type.caption.copyWith(color: p.ink3)),
              ),
            ),
        ],
      ),
    );
  }
}

class _Bullet extends StatelessWidget {
  const _Bullet({required this.text, required this.icon, this.danger = false});
  final String text;
  final IconData icon;
  final bool danger;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Icon(icon, size: 18, color: danger ? p.danger : p.ink3),
        const SizedBox(width: 8),
        Expanded(
            child: Text(text,
                style: context.type.bodySm
                    .copyWith(color: danger ? p.danger : p.ink2))),
      ]),
    );
  }
}

/// Oturumdaki kullanici sirket sahibi mi. AuthCubit agacta yoksa (yalin
/// widget testleri) owner sayilmaz.
bool sessionIsOwner(BuildContext context) {
  try {
    return context.read<AuthCubit>().state.user?.role == 'owner';
  } on ProviderNotFoundException {
    return false;
  }
}

/// Detay sayfalari icin: iptal edilmis kayitta owner'a "Yeniden aktif et" ve
/// "Kalıcı olarak sil" (islem gecmisiyle ayni akis). Owner degilse ya da kayit
/// iptal edilmemisse hicbir sey cizmez.
class LifecycleActionsCard extends StatefulWidget {
  const LifecycleActionsCard({
    super.key,
    required this.module,
    required this.id,
    required this.status,
    this.label,
    required this.onChanged,
    required this.onDeleted,
  });

  final String module;
  final String id;

  /// Kaydin ham durumu; yalniz `cancelled` iken gorunur.
  final String status;
  final String? label;

  /// Yeniden aktif edildi: detay sessizce yenilenir.
  final VoidCallback onChanged;

  /// Kalici silindi: detaydan cikilir.
  final VoidCallback onDeleted;

  @override
  State<LifecycleActionsCard> createState() => _LifecycleActionsCardState();
}

class _LifecycleActionsCardState extends State<LifecycleActionsCard> {
  String? _busy;

  Future<void> _run(String action) async {
    setState(() => _busy = action);
    final ok = await runLifecycleAction(context,
        module: widget.module,
        id: widget.id,
        action: action,
        label: widget.label);
    if (!mounted) return;
    setState(() => _busy = null);
    if (!ok) return;
    if (action == LifeAction.delete) {
      widget.onDeleted();
    } else {
      widget.onChanged();
    }
  }

  @override
  Widget build(BuildContext context) {
    final acts =
        detailActions(owner: sessionIsOwner(context), status: widget.status);
    if (!acts.any) return const SizedBox.shrink();
    final l = context.l10n;
    final p = context.palette;
    return HanioCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(l.activityDetailCancelledTitle,
            style: context.type.title.copyWith(fontWeight: FontWeight.w800)),
        const SizedBox(height: 4),
        Text(l.activityDetailCancelledHint,
            style: context.type.bodySm.copyWith(color: p.ink2)),
        const SizedBox(height: 12),
        Wrap(spacing: 8, runSpacing: 8, children: [
          if (acts.reactivate)
            HanioButton(l.activityActionReactivate,
                key: const ValueKey('life-reactivate'),
                icon: Icons.restore,
                loading: _busy == LifeAction.reactivate,
                onPressed:
                    _busy != null ? null : () => _run(LifeAction.reactivate)),
          if (acts.delete)
            HanioButton(l.activityActionDelete,
                key: const ValueKey('life-delete'),
                icon: Icons.delete_forever_outlined,
                tone: HanioTone.danger,
                loading: _busy == LifeAction.delete,
                onPressed:
                    _busy != null ? null : () => _run(LifeAction.delete)),
        ]),
      ]),
    );
  }
}
