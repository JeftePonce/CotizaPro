import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/theme/theme_controller.dart';

class AppShell extends ConsumerWidget {
  const AppShell({super.key, required this.location, required this.child});

  final String location;
  final Widget child;

  static const _destinations = [
    (label: 'Inicio', path: '/', icon: Icons.dashboard_outlined),
    (
      label: 'Materiales',
      path: '/materiales',
      icon: Icons.inventory_2_outlined,
    ),
    (label: 'Cotizar', path: '/cotizar', icon: Icons.add),
    (label: 'Historial', path: '/historial', icon: Icons.history),
    (label: 'Perfil', path: '/perfil', icon: Icons.person_outline),
  ];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final dark = ref.watch(themeModeProvider) == ThemeMode.dark;
    final scheme = Theme.of(context).colorScheme;
    return LayoutBuilder(
      builder: (context, constraints) {
        final wide = constraints.maxWidth >= 800;
        final selected = _destinations.indexWhere((d) => d.path == location);
        return Scaffold(
          appBar: AppBar(
            backgroundColor: Theme.of(context).scaffoldBackgroundColor,
            title: const Text(
              'CotizaPro',
              style: TextStyle(fontWeight: FontWeight.w800),
            ),
            actions: [
              IconButton(
                key: const Key('theme-toggle'),
                tooltip: dark ? 'Activar modo claro' : 'Activar modo oscuro',
                onPressed: () => ref.read(themeModeProvider.notifier).toggle(),
                icon: Icon(
                  dark ? Icons.light_mode_outlined : Icons.dark_mode_outlined,
                ),
              ),
              const SizedBox(width: 8),
            ],
          ),
          body: Row(
            children: [
              if (wide) ...[
                Material(
                  color: scheme.surface,
                  child: SizedBox(
                    width: 224,
                    child: SafeArea(
                      child: ListView(
                        padding: const EdgeInsets.all(12),
                        children: [
                          const Padding(
                            padding: EdgeInsets.all(12),
                            child: Text('ESPACIO PROFESIONAL'),
                          ),
                          for (var i = 0; i < _destinations.length; i++)
                            Padding(
                              padding: const EdgeInsets.symmetric(vertical: 4),
                              child: i == 2
                                  ? FilledButton.icon(
                                      key: const Key('nav-cotizar'),
                                      onPressed: () => context.go('/cotizar'),
                                      icon: const Icon(Icons.add),
                                      label: const Text('Cotizar'),
                                      style: FilledButton.styleFrom(
                                        minimumSize: const Size.fromHeight(54),
                                      ),
                                    )
                                  : ListTile(
                                      key: Key(
                                        'nav-${_destinations[i].label.toLowerCase()}',
                                      ),
                                      selected: i == selected,
                                      selectedTileColor:
                                          scheme.primaryContainer,
                                      selectedColor: scheme.onPrimaryContainer,
                                      shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(12),
                                      ),
                                      leading: Icon(_destinations[i].icon),
                                      title: Text(_destinations[i].label),
                                      onTap: () =>
                                          context.go(_destinations[i].path),
                                    ),
                            ),
                        ],
                      ),
                    ),
                  ),
                ),
                const VerticalDivider(width: 1),
              ],
              Expanded(child: child),
            ],
          ),
          bottomNavigationBar: wide
              ? null
              : Material(
                  color: scheme.surface,
                  child: SafeArea(
                    top: false,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 4,
                        vertical: 6,
                      ),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.center,
                        children: [
                          for (var i = 0; i < _destinations.length; i++)
                            Expanded(
                              child: Semantics(
                                selected: i == selected,
                                button: true,
                                child: InkWell(
                                  key: Key(
                                    'nav-${_destinations[i].label.toLowerCase()}',
                                  ),
                                  borderRadius: BorderRadius.circular(12),
                                  onTap: () =>
                                      context.go(_destinations[i].path),
                                  child: SizedBox(
                                    height: 78,
                                    child: Column(
                                      mainAxisAlignment:
                                          MainAxisAlignment.center,
                                      children: [
                                        if (i == 2)
                                          Container(
                                            width: 52,
                                            height: 48,
                                            decoration: BoxDecoration(
                                              color: scheme.primary,
                                              borderRadius:
                                                  BorderRadius.circular(16),
                                            ),
                                            child: Icon(
                                              Icons.add,
                                              size: 30,
                                              color: scheme.onPrimary,
                                            ),
                                          )
                                        else
                                          Icon(
                                            _destinations[i].icon,
                                            color: i == selected
                                                ? scheme.primary
                                                : scheme.onSurfaceVariant,
                                          ),
                                        const SizedBox(height: 4),
                                        Padding(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 2,
                                          ),
                                          child: FittedBox(
                                            fit: BoxFit.scaleDown,
                                            child: Text(
                                              _destinations[i].label,
                                              style: TextStyle(
                                                fontSize: 11,
                                                fontWeight:
                                                    i == selected || i == 2
                                                    ? FontWeight.w700
                                                    : FontWeight.w400,
                                                color: i == selected || i == 2
                                                    ? scheme.primary
                                                    : scheme.onSurfaceVariant,
                                              ),
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                ),
        );
      },
    );
  }
}
