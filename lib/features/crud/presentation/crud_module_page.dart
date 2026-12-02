import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/di/locator.dart';
import '../../../core/network/crud_api.dart';
import '../../../core/network/dio_client.dart';
import '../../../core/responsive/responsive_layout.dart';
import '../../../core/router/route_reload.dart';
import '../../../core/widgets/hanio_ui.dart';
import '../../../l10n/l10n.dart';
import '../logic/list_cubit.dart';
import '../model/module_config.dart';
import 'crud_module_mobile.dart';
import 'crud_module_web.dart';
import 'widgets/crud_form.dart';

/// Bir modulun ekrani: CrudCubit'i saglar, web/mobil tasarima ayrisir.
class CrudModulePage extends StatelessWidget {
  const CrudModulePage({super.key, required this.config});

  final ModuleConfig config;

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => CrudCubit(CrudApi(sl<DioClient>().dio, config.path)),
      child: RouteReloadListener(
        onReappear: (ctx) => ctx.read<CrudCubit>().load(null, true),
        child: ResponsiveLayout(
          mobile: CrudModuleMobile(config: config),
          web: CrudModuleWeb(config: config),
        ),
      ),
    );
  }
}

/// Liste govdesi (loading/error/empty/liste) — mobil ve web ortak kullanir.
class CrudList extends StatelessWidget {
  const CrudList({super.key, required this.config});

  final ModuleConfig config;

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<CrudCubit, CrudState>(
      builder: (context, state) {
        final cubit = context.read<CrudCubit>();
        switch (state.status) {
          case CrudStatus.loading:
            return const Center(child: CircularProgressIndicator());
          case CrudStatus.error:
            return HanioError(message: state.error, onRetry: cubit.load);
          case CrudStatus.loaded:
            if (state.items.isEmpty) {
              return ListView(padding: const EdgeInsets.all(24), children: [
                crudEmptyState(context, config, cubit),
              ]);
            }
            return RefreshIndicator(
              onRefresh: () => cubit.load(null, true),
              child: ListView.separated(
                physics: const AlwaysScrollableScrollPhysics(),
                itemCount: state.items.length,
                separatorBuilder: (_, __) => const Divider(height: 1),
                itemBuilder: (context, i) {
                  final item = state.items[i];
                  return Material(
                      type: MaterialType.transparency,
                      child: ListTile(
                        leading: CircleAvatar(
                          backgroundColor: config.color.withValues(alpha: 0.12),
                          child:
                              Icon(config.icon, color: config.color, size: 20),
                        ),
                        title: Text(config.itemTitle(item, context.l10n)),
                        subtitle: config.itemSubtitle != null
                            ? Text(config.itemSubtitle!(item, context.l10n))
                            : null,
                        trailing: const Icon(Icons.chevron_right),
                        onTap: () =>
                            openItemForm(context, config, cubit, item: item),
                      ));
                },
              ),
            );
        }
      },
    );
  }
}

/// Bos liste: arama aktifse "sonuc yok", degilse ekleme CTA'li bos durum.
Widget crudEmptyState(
    BuildContext context, ModuleConfig config, CrudCubit cubit) {
  final l = context.l10n;
  if (cubit.query.isNotEmpty) {
    return HanioNoResults(
        subtitle: l.crudSearchNoResults, onClear: () => cubit.load(''));
  }
  return HanioEmptyState(
    icon: config.icon,
    title: l.crudEmptyTitle,
    subtitle: config.canWrite ? l.crudEmptySubtitle : null,
    action: config.canWrite
        ? FilledButton.icon(
            onPressed: () => openItemForm(context, config, cubit),
            icon: const Icon(Icons.add),
            label: Text(l.crudAddRecord))
        : null,
  );
}
