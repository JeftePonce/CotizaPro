import 'package:flutter_test/flutter_test.dart';

import 'package:cotizapro/engines/ds66/models/gas_properties.dart';
import 'package:cotizapro/engines/ds66/tables/gas_properties_table.dart';

GasProperties createProperties({
  double density = 0.59,
  double pcs = 37.54,
  double temperature = 15.0,
  double pressure = 101.3,
  String source = 'Synthetic supplier test data',
}) {
  return GasProperties(
    type: GasType.naturalGas,
    relativeDensity: density,
    higherHeatingValueMjPerM3: pcs,
    referenceTemperatureC: temperature,
    referencePressureKpa: pressure,
    origin: GasPropertiesOrigin.supplierData,
    source: source,
  );
}

void main() {
  group('GasProperties', () {
    test('accepts valid supplier properties', () {
      final gas = createProperties();

      expect(gas.type, GasType.naturalGas);
      expect(gas.relativeDensity, 0.59);
      expect(gas.higherHeatingValueMjPerM3, 37.54);
      expect(gas.referenceTemperatureC, 15.0);
      expect(gas.referencePressureKpa, 101.3);
      expect(gas.isReference, isFalse);
    });

    test('rejects invalid relative density', () {
      for (final value in [0.0, -1.0, double.nan, double.infinity]) {
        expect(() => createProperties(density: value), throwsArgumentError);
      }
    });

    test('rejects invalid heating values', () {
      for (final value in [0.0, -1.0, double.nan, double.infinity]) {
        expect(() => createProperties(pcs: value), throwsArgumentError);
      }
    });

    test('rejects invalid reference pressure', () {
      for (final value in [0.0, -1.0, double.nan, double.infinity]) {
        expect(() => createProperties(pressure: value), throwsArgumentError);
      }
    });

    test('rejects invalid reference temperatures', () {
      for (final value in [-273.15, -300.0, double.nan, double.infinity]) {
        expect(() => createProperties(temperature: value), throwsArgumentError);
      }
    });

    test('requires a non-empty data source', () {
      expect(() => createProperties(source: '   '), throwsArgumentError);
    });
  });

  group('GasPropertiesTable', () {
    test('contains seven reference configurations', () {
      expect(GasReference.values.length, 7);
    });

    const expectedValues = [
      (
        reference: GasReference.townGasMetropolitan,
        type: GasType.townGas,
        density: 0.86,
        pcs: 18.84,
        pressure: 95.6,
      ),
      (
        reference: GasReference.townGasRegionVIII,
        type: GasType.townGas,
        density: 0.93,
        pcs: 21.78,
        pressure: 101.3,
      ),
      (
        reference: GasReference.catalyticLpg,
        type: GasType.catalyticLpg,
        density: 1.60,
        pcs: 95.04,
        pressure: 101.3,
      ),
      (
        reference: GasReference.lpg,
        type: GasType.lpg,
        density: 2.00,
        pcs: 119.70,
        pressure: 101.3,
      ),
      (
        reference: GasReference.naturalGasRegionsVAndMetropolitan,
        type: GasType.naturalGas,
        density: 0.59,
        pcs: 37.54,
        pressure: 101.3,
      ),
      (
        reference: GasReference.naturalGasRegionVIII,
        type: GasType.naturalGas,
        density: 0.59,
        pcs: 40.56,
        pressure: 101.3,
      ),
      (
        reference: GasReference.naturalGasRegionXII,
        type: GasType.naturalGas,
        density: 0.59,
        pcs: 39.73,
        pressure: 101.3,
      ),
    ];

    for (final expected in expectedValues) {
      test('matches regulatory values for ${expected.reference.name}', () {
        final gas = GasPropertiesTable.get(expected.reference);

        expect(gas.type, expected.type);
        expect(gas.relativeDensity, expected.density);
        expect(gas.higherHeatingValueMjPerM3, expected.pcs);
        expect(gas.referencePressureKpa, expected.pressure);
        expect(gas.referenceTemperatureC, 15.0);
        expect(gas.isReference, isTrue);
        expect(gas.origin, GasPropertiesOrigin.regulatoryReference);
        expect(gas.source, GasPropertiesTable.regulatorySource);
      });
    }
  });
}
