import 'package:flutter_test/flutter_test.dart';

import 'package:cotizapro/engines/ds66/models/gas_appliance.dart';
import 'package:cotizapro/engines/ds66/calculators/power_calculator.dart';

void main() {
  group('GasAppliance', () {
    test('calculates total appliance power', () {
      final appliance = GasAppliance(nominalPowerKw: 10, quantity: 3);

      expect(appliance.totalPowerKw, 30);
    });

    test('rejects negative power', () {
      expect(
        () => GasAppliance(nominalPowerKw: -10, quantity: 1),
        throwsArgumentError,
      );
    });

    test('rejects zero power', () {
      expect(
        () => GasAppliance(nominalPowerKw: 0, quantity: 1),
        throwsArgumentError,
      );
    });

    test('rejects infinite power', () {
      expect(
        () => GasAppliance(nominalPowerKw: double.infinity, quantity: 1),
        throwsArgumentError,
      );
    });

    test('rejects NaN power', () {
      expect(
        () => GasAppliance(nominalPowerKw: double.nan, quantity: 1),
        throwsArgumentError,
      );
    });

    test('rejects zero quantity', () {
      expect(
        () => GasAppliance(nominalPowerKw: 10, quantity: 0),
        throwsArgumentError,
      );
    });

    test('rejects negative quantity', () {
      expect(
        () => GasAppliance(nominalPowerKw: 10, quantity: -1),
        throwsArgumentError,
      );
    });
  });

  group('PowerCalculator', () {
    test('calculates one appliance', () {
      final result = PowerCalculator.installedPowerKw([
        GasAppliance(nominalPowerKw: 10, quantity: 1),
      ]);

      expect(result, 10);
    });

    test('calculates multiple appliances', () {
      final result = PowerCalculator.installedPowerKw([
        GasAppliance(nominalPowerKw: 10, quantity: 2),
        GasAppliance(nominalPowerKw: 20, quantity: 1),
        GasAppliance(nominalPowerKw: 5, quantity: 3),
      ]);

      expect(result, 55);
    });

    test('calculates decimal power values', () {
      final result = PowerCalculator.installedPowerKw([
        GasAppliance(nominalPowerKw: 7.5, quantity: 2),
        GasAppliance(nominalPowerKw: 12.3, quantity: 1),
      ]);

      expect(result, closeTo(27.3, 0.000001));
    });

    test('returns zero for an empty collection', () {
      expect(PowerCalculator.installedPowerKw([]), 0);
    });

    test('rejects non-finite calculated totals', () {
      expect(
        () => PowerCalculator.installedPowerKw([
          GasAppliance(nominalPowerKw: double.maxFinite, quantity: 2),
        ]),
        throwsStateError,
      );
    });
  });
}
