import 'package:flutter_test/flutter_test.dart';

import 'package:cotizapro/engines/ds66/calculators/lpg_cylinder_calculator.dart';
import 'package:cotizapro/engines/ds66/tables/design_temperature_catalog.dart';
import 'package:cotizapro/engines/ds66/tables/lpg_cylinder_table.dart';

void main() {
  group('DesignTemperatureCatalog', () {
    test('contains five unique station references', () {
      final entries = DesignTemperatureCatalog.all;

      expect(entries.length, 5);

      expect(entries.map((entry) => entry.stationCode).toSet().length, 5);

      expect(DesignTemperatureCatalog.version, '1.0.0');

      expect(DesignTemperatureCatalog.normalStartYear, 1991);

      expect(DesignTemperatureCatalog.normalEndYear, 2020);
    });

    test('preserves historical minimum temperatures', () {
      const expected = {
        360019: -3.8,
        200006: 7.6,
        520006: -18.7,
        330020: -4.6,
        390006: -7.2,
      };

      for (final item in expected.entries) {
        final reference = DesignTemperatureCatalog.findByStationCode(item.key)!;

        expect(reference.historicalMinimumC, item.value);

        expect(reference.coldestMonth, item.key == 200006 ? 8 : 7);
      }
    });

    test('applies the five-degree temperature adjustment', () {
      const expected = {
        360019: 1.2,
        200006: 12.6,
        520006: -13.7,
        330020: 0.4,
        390006: -2.2,
      };

      for (final item in expected.entries) {
        final reference = DesignTemperatureCatalog.findByStationCode(item.key)!;

        expect(reference.referenceTemperatureC, closeTo(item.value, 1e-9));
      }
    });

    test('resolves existing LPG reference table rows', () {
      const expected = {
        360019: 0,
        200006: 10,
        520006: -15,
        330020: 0,
        390006: -5,
      };

      for (final item in expected.entries) {
        final reference = DesignTemperatureCatalog.findByStationCode(item.key)!;

        expect(reference.vaporizationTableTemperatureC, item.value);

        expect(reference.consumptionTableTemperatureC, item.value);
      }
    });

    test('supports case-insensitive accent-insensitive search', () {
      final matches = DesignTemperatureCatalog.search(' CONCEPCION ');

      expect(matches.length, 1);
      expect(matches.single.stationCode, 360019);

      expect(
        DesignTemperatureCatalog.search('quinta').single.stationCode,
        330020,
      );

      expect(
        DesignTemperatureCatalog.search('520006').single.stationCode,
        520006,
      );

      expect(DesignTemperatureCatalog.search('').length, 5);
    });

    test('does not infer unknown locations', () {
      expect(DesignTemperatureCatalog.findByStationCode(0), isNull);

      expect(DesignTemperatureCatalog.search('comuna desconocida'), isEmpty);

      expect(DesignTemperatureCatalog.search('Puente Alto'), isEmpty);
    });

    test('preserves documentary sources', () {
      for (final reference in DesignTemperatureCatalog.all) {
        final historical = Uri.parse(reference.historicalSource);

        final normal = Uri.parse(reference.climatologicalNormalSource);

        expect(historical.scheme, 'https');
        expect(normal.scheme, 'https');

        expect(historical.host, 'climatologia.meteochile.gob.cl');

        expect(normal.host, 'climatologia.meteochile.gob.cl');

        expect(historical.pathSegments.last, reference.stationCode.toString());

        expect(normal.pathSegments.last, reference.stationCode.toString());

        expect(reference.regulatorySource, 'DS66/2007, Article 63.3.3');
      }
    });

    test('integrates references with the vaporization calculator', () {
      for (final reference in DesignTemperatureCatalog.all) {
        // Synthetic demand for software verification.
        final result = LpgCylinderCalculator.calculateVaporization(
          installedPowerKw: 1,
          cylinderType: LpgCylinderType.kg45,
          regime: ConsumptionRegime.intermittent,
          temperatureC: reference.referenceTemperatureC,
        );

        expect(result.requestedTemperatureC, reference.referenceTemperatureC);

        expect(
          result.tableTemperatureC,
          reference.vaporizationTableTemperatureC,
        );

        expect(
          result.vaporizationPerCylinderKw,
          LpgCylinderTable.vaporizationKw(
            cylinderType: LpgCylinderType.kg45,
            regime: ConsumptionRegime.intermittent,
            temperatureC: reference.vaporizationTableTemperatureC,
          ),
        );
      }
    });

    test('preserves immutable catalog collections', () {
      expect(
        () => DesignTemperatureCatalog.all.clear(),
        throwsUnsupportedError,
      );

      expect(
        () => DesignTemperatureCatalog.search('Santiago').clear(),
        throwsUnsupportedError,
      );
    });
  });
}
