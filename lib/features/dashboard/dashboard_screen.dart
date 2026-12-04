import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';

import '../../app/theme/app_colors.dart';
import '../../shared/widgets/page_content.dart';

class DashboardScreen extends StatelessWidget {
  const DashboardScreen({super.key});

  @override
  Widget build(BuildContext context) => PageContent(
    title: 'Resumen general',
    subtitle: 'Tu espacio profesional',
    children: [
      Container(
        padding: const EdgeInsets.all(22),
        decoration: BoxDecoration(
          color: AppColors.primary,
          borderRadius: BorderRadius.circular(20),
        ),
        child: const Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Total cotizado este mes',
              style: TextStyle(color: AppColors.accent),
            ),
            SizedBox(height: 8),
            Text(
              r'$0',
              style: TextStyle(
                color: Colors.white,
                fontSize: 36,
                fontWeight: FontWeight.bold,
              ),
            ),
            SizedBox(height: 8),
            Text(
              '0 cotizaciones realizadas',
              style: TextStyle(color: AppColors.accent),
            ),
          ],
        ),
      ),
      const SizedBox(height: 16),
      LayoutBuilder(
        builder: (context, constraints) {
          final availableWidth = constraints.maxWidth;

          if (!availableWidth.isFinite || availableWidth < 100) {
            return const SizedBox.shrink();
          }

          final columns = availableWidth >= 650
              ? 4
              : availableWidth >= 300
              ? 2
              : 1;

          final width = (availableWidth - (columns - 1) * 12) / columns;
          return Wrap(
            spacing: 12,
            runSpacing: 12,
            children: [
              for (final item in const [
                (
                  title: 'Cotizaciones',
                  value: '0',
                  icon: Icons.description_outlined,
                ),
                (title: 'Borradores', value: '0', icon: Icons.edit_note),
                (
                  title: 'Aceptadas',
                  value: '0',
                  icon: Icons.check_circle_outline,
                ),
                (
                  title: 'Utilidad estimada',
                  value: r'$0',
                  icon: Icons.trending_up,
                ),
              ])
                SizedBox(
                  width: width,
                  child: Card(
                    child: Padding(
                      padding: const EdgeInsets.all(14),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Icon(
                            item.icon,
                            color: Theme.of(context).colorScheme.primary,
                          ),
                          const SizedBox(height: 10),
                          Text(item.title),
                          const SizedBox(height: 6),
                          Text(
                            item.value,
                            style: Theme.of(context).textTheme.headlineSmall,
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
            ],
          );
        },
      ),
      const SizedBox(height: 24),
      Text('Actividad reciente', style: Theme.of(context).textTheme.titleLarge),
      const SizedBox(height: 12),
      const EmptyState(
        icon: Icons.receipt_long_outlined,
        title: 'Aún no tienes cotizaciones',
        description: 'Tus cotizaciones aparecerán aquí.',
      ),
      const SizedBox(height: 16),
      FilledButton.icon(
        onPressed: () => context.go('/cotizar'),
        icon: const Icon(Icons.add),
        label: const Text('Nueva cotización'),
      ),
    ],
  );
}
