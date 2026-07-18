import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../../config/module_registry.dart';
import '../../../auth/logic/auth_cubit.dart';
import '../widgets/intro_slider.dart';
import '../widgets/module_card.dart';
import '../widgets/profile_menu.dart';

class HomeMobilePage extends StatelessWidget {
  const HomeMobilePage({super.key});

  @override
  Widget build(BuildContext context) {
    final user = context.select((AuthCubit c) => c.state.user);

    return Scaffold(
      appBar: AppBar(
        centerTitle: false,
        leadingWidth: 60,
        leading: Padding(
          padding: const EdgeInsets.only(left: 12),
          child: InkWell(
            customBorder: const CircleBorder(),
            onTap: () => showProfileMenu(context),
            child: CircleAvatar(radius: 18, child: Text(initialsOf(user?.name))),
          ),
        ),
        title: const Text('Mio'),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 8),
            child: Badge(
              label: const Text('3'),
              child: IconButton(
                icon: const Icon(Icons.notifications_outlined),
                onPressed: () => ScaffoldMessenger.of(context)
                  ..hideCurrentSnackBar()
                  ..showSnackBar(const SnackBar(content: Text('Bildirimler yakinda'))),
              ),
            ),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          const IntroSlider(),
          const SizedBox(height: 24),
          Text('Moduller', style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 12),
          GridView.count(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            crossAxisCount: 2,
            mainAxisSpacing: 12,
            crossAxisSpacing: 12,
            childAspectRatio: 1.25,
            children: [
              for (final c in kModuleConfigs)
                ModuleCard(
                  icon: c.icon,
                  title: c.title,
                  color: c.color,
                  onTap: () => context.go(c.route),
                ),
            ],
          ),
        ],
      ),
    );
  }
}
