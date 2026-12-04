import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:cotizapro/app/app.dart';

void main() {
  testWidgets('Navegación móvil y cambio de tema', (tester) async {
    await tester.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(const ProviderScope(child: CotizaProApp()));
    await tester.pumpAndSettle();
    expect(find.text('Resumen general'), findsOneWidget);
    await tester.tap(find.byKey(const Key('nav-cotizar')));
    await tester.pumpAndSettle();
    expect(find.text('Selecciona el tipo de servicio'), findsOneWidget);
    await tester.tap(find.text('Calefont'));
    await tester.pumpAndSettle();
    expect(find.text('Servicio seleccionado: Calefont'), findsOneWidget);
    await tester.tap(find.byKey(const Key('theme-toggle')));
    await tester.pumpAndSettle();
    expect(
      tester.widget<MaterialApp>(find.byType(MaterialApp)).themeMode,
      ThemeMode.light,
    );
    await tester.tap(find.byKey(const Key('nav-historial')));
    await tester.pumpAndSettle();
    expect(find.text('Sin cotizaciones guardadas'), findsOneWidget);
  });

  testWidgets('Navegación lateral en escritorio', (tester) async {
    await tester.binding.setSurfaceSize(const Size(1280, 900));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(const ProviderScope(child: CotizaProApp()));
    await tester.pumpAndSettle();
    expect(find.text('ESPACIO PROFESIONAL'), findsOneWidget);
    await tester.tap(find.byKey(const Key('nav-materiales')));
    await tester.pumpAndSettle();
    expect(find.text('Catálogo sin datos'), findsOneWidget);
    await tester.tap(find.byKey(const Key('nav-perfil')));
    await tester.pumpAndSettle();
    expect(find.text('Perfil sin configurar'), findsOneWidget);
  });
}
