import 'package:material_ui/material_ui.dart';

import '../../shared/widgets/page_content.dart';

class MaterialsScreen extends StatelessWidget {
  const MaterialsScreen({super.key});

  @override
  Widget build(BuildContext context) => const PageContent(
    title: 'Materiales',
    subtitle: 'Catálogo de precios referenciales',
    children: [
      EmptyState(
        icon: Icons.inventory_2_outlined,
        title: 'Catálogo sin datos',
        description:
            'La actualización automática se incorporará en una próxima etapa.',
      ),
    ],
  );
}
