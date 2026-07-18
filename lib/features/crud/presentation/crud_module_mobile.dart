import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../logic/list_cubit.dart';
import '../model/module_config.dart';
import 'crud_module_page.dart';
import 'widgets/crud_form.dart';

class CrudModuleMobile extends StatelessWidget {
  const CrudModuleMobile({super.key, required this.config});

  final ModuleConfig config;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(config.title),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: () => context.go('/home'),
        ),
      ),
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
            padding: const EdgeInsets.fromLTRB(12, 12, 12, 4),
            child: TextField(
              onSubmitted: (q) => context.read<CrudCubit>().load(q),
              decoration: const InputDecoration(
                isDense: true,
                hintText: 'Ara',
                prefixIcon: Icon(Icons.search),
              ),
            ),
          ),
          Expanded(child: CrudList(config: config)),
        ],
      ),
    );
  }
}
