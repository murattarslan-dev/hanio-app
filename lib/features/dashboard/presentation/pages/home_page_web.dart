import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../auth/logic/auth_cubit.dart';
import '../../data/module_item.dart';
import '../widgets/dashboard_sidebar.dart';
import '../widgets/intro_slider.dart';
import '../widgets/kpi_card.dart';
import '../widgets/module_card.dart';

class HomeWebPage extends StatelessWidget {
  const HomeWebPage({super.key});

  @override
  Widget build(BuildContext context) {
    final user = context.select((AuthCubit c) => c.state.user);
    final scheme = Theme.of(context).colorScheme;

    return Scaffold(
      body: Row(
        children: [
          const DashboardSidebar(),
          Expanded(
            child: Column(
              children: [
                // Ust bar: karsilama + bildirim
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 16),
                  decoration: BoxDecoration(
                    color: scheme.surface,
                    border: Border(bottom: BorderSide(color: scheme.outlineVariant)),
                  ),
                  child: Row(
                    children: [
                      Text('Hos geldin, ${user?.name ?? ''}',
                          style: Theme.of(context).textTheme.titleLarge),
                      const Spacer(),
                      Badge(
                        label: const Text('3'),
                        child: IconButton(
                          icon: const Icon(Icons.notifications_outlined),
                          onPressed: () => ScaffoldMessenger.of(context)
                            ..hideCurrentSnackBar()
                            ..showSnackBar(
                                const SnackBar(content: Text('Bildirimler yakinda'))),
                        ),
                      ),
                    ],
                  ),
                ),
                Expanded(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.all(28),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const IntroSlider(height: 200),
                        const SizedBox(height: 28),
                        Wrap(
                          spacing: 16,
                          runSpacing: 16,
                          children: const [
                            KpiCard(
                                icon: Icons.account_balance_wallet_outlined,
                                label: 'Bugunku tahsilat',
                                value: '₺12.400',
                                color: Color(0xFF0F6E56)),
                            KpiCard(
                                icon: Icons.receipt_long_outlined,
                                label: 'Acik siparis',
                                value: '8',
                                color: Color(0xFF059669)),
                            KpiCard(
                                icon: Icons.checklist_outlined,
                                label: 'Bekleyen gorev',
                                value: '5',
                                color: Color(0xFFDB2777)),
                            KpiCard(
                                icon: Icons.error_outline,
                                label: 'Vadesi gecen',
                                value: '₺3.200',
                                color: Color(0xFFEA580C)),
                          ],
                        ),
                        const SizedBox(height: 32),
                        Text('Moduller', style: Theme.of(context).textTheme.titleMedium),
                        const SizedBox(height: 14),
                        Wrap(
                          spacing: 16,
                          runSpacing: 16,
                          children: [
                            for (final m in kModules)
                              SizedBox(width: 200, child: ModuleCard(item: m)),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
