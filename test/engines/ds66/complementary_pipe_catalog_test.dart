import 'package:flutter_test/flutter_test.dart';

import 'package:cotizapro/engines/ds66/models/pipe_specification.dart';
import 'package:cotizapro/engines/ds66/tables/complementary_pipe_catalog.dart';

void main() {
  group('ComplementaryPipeCatalog', () {
    test('contains unique documented references', () {
      final entries = ComplementaryPipeCatalog.all;

      expect(entries.length, 11);

      expect(entries.map((entry) => entry.id).toSet().length, entries.length);

      expect(ComplementaryPipeCatalog.version, '1.1.0');

      expect(ComplementaryPipeCatalog.reviewedOn, '2026-12-06');
    });

    test('filters references by material', () {
      expect(
        ComplementaryPipeCatalog.forMaterial(PipeMaterial.copper).length,
        4,
      );

      expect(
        ComplementaryPipeCatalog.forMaterial(PipeMaterial.polyethylene).length,
        6,
      );

      expect(
        ComplementaryPipeCatalog.forMaterial(PipeMaterial.multilayer).length,
        1,
      );

      expect(ComplementaryPipeCatalog.forMaterial(PipeMaterial.steel), isEmpty);
    });

    test('calculates declared copper geometry', () {
      const expected = {
        'conmetal-k-012': 13.385,
        'conmetal-k-034': 18.923,
        'conmetal-k-100': 25.273,
        'conmetal-k-112': 37.617,
      };

      for (final item in expected.entries) {
        final reference = ComplementaryPipeCatalog.findById(item.key)!;

        final geometry = reference.declaredGeometry!;

        expect(reference.brand, 'Conmetal');
        expect(reference.series, 'Type K');

        expect(reference.wallThicknessBasis, WallThicknessBasis.declared);

        expect(geometry.internalDiameterMm, closeTo(item.value, 1e-9));

        expect(geometry.material, PipeMaterial.copper);
        expect(geometry.isDiameterCalculated, isTrue);
        expect(geometry.source, reference.source);
      }
    });

    test('preserves minimum PE wall thickness data', () {
      const expected = {20: 3.0, 25: 3.0, 32: 3.0, 40: 3.7, 50: 4.6, 63: 5.8};

      for (final item in expected.entries) {
        final reference = ComplementaryPipeCatalog.findById(
          'vinilit-pe100-${item.key}',
        )!;

        expect(reference.brand, 'Vinilit');
        expect(reference.series, 'PE 100');

        expect(reference.externalDiameterMm, item.key.toDouble());

        expect(reference.wallThicknessMm, item.value);

        expect(reference.wallThicknessBasis, WallThicknessBasis.minimum);

        // Minimum wall thickness must not be
        // interpreted as declared hydraulic geometry.
        expect(reference.declaredGeometry, isNull);
      }
    });

    test('preserves multicapa registry identification', () {
      final reference = ComplementaryPipeCatalog.findById(
        'riifo-1620-pex-al-pex',
      )!;

      expect(reference.brand, 'RIIFO');
      expect(reference.series, 'PEX-AL-PEX');
      expect(reference.material, PipeMaterial.multilayer);

      expect(reference.nominalDesignation, '1620 / DN 20 mm');

      expect(reference.productRegistryReference, 'SEC 538643 / G-022-06-1073');

      expect(reference.externalDiameterMm, isNull);
      expect(reference.wallThicknessMm, isNull);
      expect(reference.declaredGeometry, isNull);

      expect(reference.wallThicknessBasis, WallThicknessBasis.unknown);
    });

    test('enables only experimental copper K calculations', () {
      for (final reference in ComplementaryPipeCatalog.all) {
        final expectedSupport =
            reference.material == PipeMaterial.copper &&
            reference.series == 'Type K';

        expect(reference.supportsHydraulicCalculation, expectedSupport);

        expect(reference.requiresProfessionalValidation, isTrue);

        if (expectedSupport) {
          expect(reference.hydraulicBlockers, isEmpty);
        } else {
          expect(
            reference.hydraulicBlockers,
            contains(ComplementaryPipeBlocker.hydraulicMethodNotValidated),
          );
        }
      }
    });

    test('preserves material-specific calculation blockers', () {
      final copper = ComplementaryPipeCatalog.findById('conmetal-k-012')!;

      final pe = ComplementaryPipeCatalog.findById('vinilit-pe100-32')!;

      final multilayer = ComplementaryPipeCatalog.findById(
        'riifo-1620-pex-al-pex',
      )!;

      expect(copper.hydraulicBlockers, isEmpty);
      expect(copper.requiresProfessionalValidation, isTrue);

      expect(
        pe.hydraulicBlockers,
        unorderedEquals([
          ComplementaryPipeBlocker.hydraulicMethodNotValidated,
          ComplementaryPipeBlocker.minimumWallThicknessOnly,
        ]),
      );

      expect(
        multilayer.hydraulicBlockers,
        unorderedEquals([
          ComplementaryPipeBlocker.hydraulicMethodNotValidated,
          ComplementaryPipeBlocker.missingDimensions,
          ComplementaryPipeBlocker.manufacturerSizingDocumentationMissing,
        ]),
      );
    });

    test('preserves documentary source links', () {
      for (final reference in ComplementaryPipeCatalog.all) {
        final uri = Uri.parse(reference.source);

        expect(uri.scheme, 'https');
        expect(uri.host, isNotEmpty);
        expect(reference.source.trim(), isNotEmpty);
      }
    });

    test('returns null for unknown references', () {
      expect(ComplementaryPipeCatalog.findById('unknown'), isNull);

      expect(ComplementaryPipeCatalog.findById(''), isNull);
    });

    test('preserves immutable catalog collections', () {
      expect(
        () => ComplementaryPipeCatalog.all.clear(),
        throwsUnsupportedError,
      );

      expect(
        () => ComplementaryPipeCatalog.forMaterial(PipeMaterial.copper).clear(),
        throwsUnsupportedError,
      );

      final reference = ComplementaryPipeCatalog.findById('conmetal-k-012')!;

      expect(() => reference.hydraulicBlockers.clear(), throwsUnsupportedError);
    });
  });
}
