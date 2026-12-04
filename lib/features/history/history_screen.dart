import 'package:material_ui/material_ui.dart';

import '../../shared/widgets/page_content.dart';

class HistoryScreen extends StatelessWidget {
  const HistoryScreen({super.key});

  @override
  Widget build(BuildContext context) => const PageContent(
    title: 'Historial',
    subtitle: 'Cotizaciones y borradores',
    children: [
      EmptyState(
        icon: Icons.history,
        title: 'Sin cotizaciones guardadas',
        description: 'Aquí podrás consultar tus cotizaciones y sus versiones.',
      ),
    ],
  );
}
