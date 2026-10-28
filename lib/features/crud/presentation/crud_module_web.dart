import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../logic/list_cubit.dart';
import '../model/module_config.dart';
import 'crud_module_page.dart';
import 'widgets/crud_form.dart';

class CrudModuleWeb extends StatelessWidget {
  const CrudModuleWeb({super.key, required this.config});

  final ModuleConfig config;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Column(
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 16),
          decoration: BoxDecoration(
            color: scheme.surface,
            border: Border(bottom: BorderSide(color: scheme.outlineVariant)),
          ),
          child: Row(
            children: [
              Text(config.title, style: Theme.of(context).textTheme.titleLarge),
              const Spacer(),
              SizedBox(
                width: 260,
                child: TextField(
                  onSubmitted: (q) => context.read<CrudCubit>().load(q),
                  decoration: const InputDecoration(
                    isDense: true,
                    hintText: 'Ara',
                    prefixIcon: Icon(Icons.search),
                  ),
                ),
              ),
              if (config.canWrite)
                Padding(
                  padding: const EdgeInsets.only(left: 12),
                  child: FilledButton.icon(
                    onPressed: () => openItemForm(
                        context, config, context.read<CrudCubit>()),
                    icon: const Icon(Icons.add),
                    label: const Text('Ekle'),
                  ),
                ),
            ],
          ),
        ),
        Expanded(child: CrudList(config: config)),
      ],
    );
  }
}
