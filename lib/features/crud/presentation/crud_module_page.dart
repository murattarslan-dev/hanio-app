import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/di/locator.dart';
import '../../../core/network/crud_api.dart';
import '../../../core/network/dio_client.dart';
import '../../../core/responsive/responsive_layout.dart';
import '../../../core/router/route_reload.dart';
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
        onReappear: (ctx) => ctx.read<CrudCubit>().load(),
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
        switch (state.status) {
          case CrudStatus.loading:
            return const Center(child: CircularProgressIndicator());
          case CrudStatus.error:
            return Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(state.error ?? 'Hata'),
                  const SizedBox(height: 12),
                  FilledButton(
                    onPressed: () => context.read<CrudCubit>().load(),
                    child: const Text('Tekrar dene'),
                  ),
                ],
              ),
            );
          case CrudStatus.loaded:
            if (state.items.isEmpty) {
              return Center(
                child: Text('Kayit yok',
                    style: TextStyle(
                        color: Theme.of(context).colorScheme.outline)),
              );
            }
            return RefreshIndicator(
              onRefresh: () => context.read<CrudCubit>().load(),
              child: ListView.separated(
                itemCount: state.items.length,
                separatorBuilder: (_, __) => const Divider(height: 1),
                itemBuilder: (context, i) {
                  final item = state.items[i];
                  return ListTile(
                    leading: CircleAvatar(
                      backgroundColor: config.color.withValues(alpha: 0.12),
                      child: Icon(config.icon, color: config.color, size: 20),
                    ),
                    title: Text(config.itemTitle(item)),
                    subtitle: config.itemSubtitle != null
                        ? Text(config.itemSubtitle!(item))
                        : null,
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => openItemForm(
                        context, config, context.read<CrudCubit>(),
                        item: item),
                  );
                },
              ),
            );
        }
      },
    );
  }
}
