import 'package:material_ui/material_ui.dart';

import '../../shared/widgets/page_content.dart';

class ProfileScreen extends StatelessWidget {
  const ProfileScreen({super.key});

  @override
  Widget build(BuildContext context) => const PageContent(
    title: 'Perfil profesional',
    subtitle: 'Datos y configuración',
    children: [
      EmptyState(
        icon: Icons.person_outline,
        title: 'Perfil sin configurar',
        description: 'La autenticación y los datos profesionales se incorporarán en una próxima etapa.',
      ),
    ],
  );
}
