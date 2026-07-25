import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/app_theme.dart';
import '../logic/list_cubit.dart';
import '../model/module_config.dart';
import 'crud_module_page.dart';
import 'widgets/crud_form.dart';

class CrudModuleMobile extends StatelessWidget {
  const CrudModuleMobile({super.key, required this.config});

  final ModuleConfig config;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Scaffold(
      floatingActionButton: config.canWrite
          ? FloatingActionButton(
              onPressed: () =>
                  openItemForm(context, config, context.read<CrudCubit>()),
              child: const Icon(Icons.add),
            )
          : null,
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
            child: TextField(
              onSubmitted: (q) => context.read<CrudCubit>().load(q),
              decoration: InputDecoration(
                isDense: true,
                hintText: 'Ara',
                prefixIcon: Icon(Icons.search, size: 20, color: p.ink3),
              ),
            ),
          ),
          Expanded(child: _CrudCardList(config: config)),
        ],
      ),
    );
  }
}

/// Generic liste — satirlar tasarima gore kart olarak cizilir.
/// CrudCubit / CrudState is mantigi aynen korunur; sadece gorsel katman.
class _CrudCardList extends StatelessWidget {
  const _CrudCardList({required this.config});

  final ModuleConfig config;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;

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
                  Icon(Icons.error_outline, color: p.danger, size: 28),
                  const SizedBox(height: 10),
                  Text(
                    state.error ?? 'Hata',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: p.ink2, fontSize: 13.5),
                  ),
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
                child: Container(
                  margin: const EdgeInsets.symmetric(horizontal: 16),
                  padding: const EdgeInsets.symmetric(
                      horizontal: 20, vertical: 28),
                  decoration: BoxDecoration(
                    color: p.surface,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: p.line2),
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(config.icon, color: p.ink3, size: 26),
                      const SizedBox(height: 10),
                      Text(
                        'Kayit yok',
                        style: TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 15,
                          color: p.onSurface,
                        ),
                      ),
                    ],
                  ),
                ),
              );
            }
            return RefreshIndicator(
              onRefresh: () => context.read<CrudCubit>().load(),
              child: ListView.separated(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 116),
                itemCount: state.items.length,
                separatorBuilder: (_, __) => const SizedBox(height: 10),
                itemBuilder: (context, i) {
                  final item = state.items[i];
                  final subtitle = config.itemSubtitle?.call(item);
                  return _CrudRowCard(
                    config: config,
                    title: config.itemTitle(item),
                    subtitle: subtitle,
                    onTap: () => openItemForm(
                      context,
                      config,
                      context.read<CrudCubit>(),
                      item: item,
                    ),
                  );
                },
              ),
            );
        }
      },
    );
  }
}

class _CrudRowCard extends StatelessWidget {
  const _CrudRowCard({
    required this.config,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final ModuleConfig config;
  final String title;
  final String? subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: onTap,
        child: Container(
          decoration: BoxDecoration(
            color: p.surface,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: p.line),
            boxShadow: p.shadowSm,
          ),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
          child: Row(
            children: [
              Container(
                width: 48,
                height: 48,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: config.color.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(13),
                ),
                child: Icon(config.icon, color: config.color, size: 20),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 14.5,
                        color: p.onSurface,
                      ),
                    ),
                    if (subtitle != null && subtitle!.isNotEmpty) ...[
                      const SizedBox(height: 2),
                      Text(
                        subtitle!,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: 12, color: p.ink3),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Icon(Icons.chevron_right, size: 20, color: p.ink3),
            ],
          ),
        ),
      ),
    );
  }
}
