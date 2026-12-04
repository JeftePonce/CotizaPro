import 'package:material_ui/material_ui.dart';

import '../../shared/widgets/page_content.dart';

class QuoteScreen extends StatefulWidget {
  const QuoteScreen({super.key});
  @override
  State<QuoteScreen> createState() => _QuoteScreenState();
}

class _QuoteScreenState extends State<QuoteScreen> {
  String? _selected;
  static const _services = [
    (label: 'Calefont', icon: Icons.local_fire_department_outlined),
    (label: 'Cocinas', icon: Icons.kitchen_outlined),
    (label: 'Redes de gas', icon: Icons.account_tree_outlined),
    (label: 'Grifería', icon: Icons.water_drop_outlined),
    (label: 'Agua potable', icon: Icons.water_outlined),
    (label: 'Otros servicios', icon: Icons.build_outlined),
  ];

  @override
  Widget build(BuildContext context) => PageContent(
    title: 'Nueva cotización',
    subtitle: 'Selecciona el tipo de servicio',
    children: [
      for (final service in _services)
        Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: Card(
            child: ListTile(
              leading: Icon(service.icon),
              title: Text(service.label),
              selected: _selected == service.label,
              trailing: Icon(
                _selected == service.label
                    ? Icons.check_circle_outline
                    : Icons.chevron_right,
              ),
              onTap: () => setState(() => _selected = service.label),
            ),
          ),
        ),
      if (_selected != null) ...[
        const SizedBox(height: 12),
        Text('Servicio seleccionado: $_selected'),
        const Text(
          'El formulario y los cálculos se incorporarán en una etapa posterior.',
        ),
      ],
    ],
  );
}
