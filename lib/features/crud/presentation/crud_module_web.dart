import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../config/module_registry.dart' show moduleTitle;
import '../../../l10n/l10n.dart';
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
              Text(moduleTitle(context.l10n, config),
                  style: Theme.of(context).textTheme.titleLarge),
              const Spacer(),
              SizedBox(
                width: 260,
                child: TextField(
                  onSubmitted: (q) => context.read<CrudCubit>().load(q),
                  decoration: InputDecoration(
                    isDense: true,
                    hintText: context.l10n.crudSearchHint,
                    prefixIcon: const Icon(Icons.search),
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
                    label: Text(context.l10n.crudAdd),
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
