import 'package:flutter_test/flutter_test.dart';

import 'package:cotizapro/engines/ds66/calculators/pressure_availability_calculator.dart';
import 'package:cotizapro/engines/ds66/models/gas_properties.dart';
import 'package:cotizapro/engines/ds66/tables/gas_properties_table.dart';

/// Synthetic fixtures for software verification only.
PressureAvailabilityResult calculate({
  GasReference reference = GasReference.naturalGasRegionsVAndMetropolitan,
  double supplyPressurePa = 2000,
  double frictionLossPa = 100,
  double heightM = 15,
  double? minimumPressurePa,
  String? source,
}) {
  return PressureAvailabilityCalculator.calculate(
    gas: GasPropertiesTable.get(reference),
    supplyGaugePressurePa: supplyPressurePa,
    cumulativeFrictionLossPa: frictionLossPa,
    heightDifferenceM: heightM,
    minimumAppliancePressurePa: minimumPressurePa,
    appliancePressureSource: source,
  );
}

void main() {
  group('PressureAvailabilityCalculator', () {
    test('calculates positive natural gas height change', () {
      final result = calculate();

      expect(result.heightPressureChangePa, closeTo(73.8, 1e-9));

      expect(result.heightPressureChangePa, greaterThan(0));
    });

    test('calculates negative LPG height change', () {
      final result = calculate(reference: GasReference.lpg);

      expect(result.heightPressureChangePa, closeTo(-180, 1e-9));
    });

    test('returns zero height correction at equal elevations', () {
      final result = calculate(heightM: 0);

      expect(result.heightPressureChangePa, 0);
      expect(result.estimatedGaugePressurePa, 1900);
    });

    test('supports signed elevation differences', () {
      final result = calculate(heightM: -15);

      expect(result.heightPressureChangePa, closeTo(-73.8, 1e-9));

      expect(result.estimatedGaugePressurePa, closeTo(1826.2, 1e-9));
    });

    test('identifies the regulatory height threshold', () {
      expect(calculate(heightM: 9).aboveRegulatoryHeightThreshold, isFalse);

      expect(calculate(heightM: 10).aboveRegulatoryHeightThreshold, isFalse);

      expect(calculate(heightM: 10.01).aboveRegulatoryHeightThreshold, isTrue);

      expect(calculate(heightM: -15).aboveRegulatoryHeightThreshold, isFalse);
    });

    test('combines supply, friction and height', () {
      final result = calculate();

      expect(result.supplyGaugePressurePa, 2000);
      expect(result.cumulativeFrictionLossPa, 100);
      expect(result.heightDifferenceM, 15);

      expect(result.netPressureDropPa, closeTo(26.2, 1e-9));

      expect(result.estimatedGaugePressurePa, closeTo(1973.8, 1e-9));
    });

    test('returns documented Table VIII reference limits', () {
      expect(
        PressureAvailabilityCalculator.referenceMaximumLossPa(
          GasType.naturalGas,
        ),
        120,
      );

      expect(
        PressureAvailabilityCalculator.referenceMaximumLossPa(GasType.lpg),
        150,
      );

      expect(
        PressureAvailabilityCalculator.referenceMaximumLossPa(GasType.townGas),
        120,
      );

      expect(
        PressureAvailabilityCalculator.referenceMaximumLossPa(
          GasType.catalyticLpg,
        ),
        isNull,
      );
    });

    test('compares friction and net pressure drop separately', () {
      final result = calculate(frictionLossPa: 150, heightM: 15);

      expect(result.frictionExceedsReferenceLimit, isTrue);

      expect(result.netDropExceedsReferenceLimit, isFalse);

      final boundary = calculate(frictionLossPa: 120, heightM: 0);

      expect(boundary.frictionExceedsReferenceLimit, isFalse);

      expect(boundary.netDropExceedsReferenceLimit, isFalse);
    });

    test('uses a strict appliance minimum comparison', () {
      final above = calculate(
        heightM: 0,
        minimumPressurePa: 1800,
        source: 'Synthetic appliance test data',
      );

      final equal = calculate(
        heightM: 0,
        minimumPressurePa: 1900,
        source: 'Synthetic appliance test data',
      );

      final below = calculate(
        heightM: 0,
        minimumPressurePa: 1950,
        source: 'Synthetic appliance test data',
      );

      expect(above.pressureAboveApplianceMinimum, isTrue);

      expect(equal.pressureAboveApplianceMinimum, isFalse);

      expect(below.pressureAboveApplianceMinimum, isFalse);
    });

    test('preserves unknown requirements as null', () {
      final result = calculate(reference: GasReference.catalyticLpg);

      expect(result.referenceMaximumLossPa, isNull);
      expect(result.frictionExceedsReferenceLimit, isNull);
      expect(result.netDropExceedsReferenceLimit, isNull);
      expect(result.pressureAboveApplianceMinimum, isNull);
    });

    test('does not expose exhausted pressure as available', () {
      for (final loss in [2000.0, 2500.0]) {
        final result = calculate(frictionLossPa: loss, heightM: 0);

        expect(result.pressureExhausted, isTrue);
        expect(result.estimatedGaugePressurePa, isNull);

        expect(result.arithmeticGaugePressurePa, lessThanOrEqualTo(0));
      }
    });

    test('detects pressure outside the upper method range', () {
      final result = calculate(
        supplyPressurePa: 9900,
        frictionLossPa: 0,
        heightM: 30,
      );

      expect(result.outsideUpperPressureRange, isTrue);
      expect(result.estimatedGaugePressurePa, isNull);

      expect(() => calculate(supplyPressurePa: 10000), throwsUnsupportedError);
    });

    test('rejects invalid numerical inputs', () {
      for (final value in [
        double.nan,
        double.infinity,
        double.negativeInfinity,
      ]) {
        expect(() => calculate(heightM: value), throwsArgumentError);

        expect(() => calculate(supplyPressurePa: value), throwsArgumentError);

        expect(() => calculate(frictionLossPa: value), throwsArgumentError);
      }

      expect(() => calculate(supplyPressurePa: 0), throwsArgumentError);

      expect(() => calculate(supplyPressurePa: -1), throwsArgumentError);

      expect(() => calculate(frictionLossPa: -1), throwsArgumentError);

      for (final minimum in [0.0, -1.0, double.nan, double.infinity]) {
        expect(
          () => calculate(
            minimumPressurePa: minimum,
            source: 'Synthetic appliance test data',
          ),
          throwsArgumentError,
        );
      }
    });

    test('requires documented appliance pressure data', () {
      for (final source in [null, '', '   ']) {
        expect(
          () => calculate(minimumPressurePa: 1800, source: source),
          throwsArgumentError,
        );
      }

      final result = calculate(
        minimumPressurePa: 1800,
        source: 'Synthetic appliance test data',
      );

      expect(result.appliancePressureSource, 'Synthetic appliance test data');

      expect(
        result.heightFormulaSource,
        PressureAvailabilityCalculator.heightFormulaSource,
      );

      expect(
        result.pressureLimitSource,
        PressureAvailabilityCalculator.pressureLimitSource,
      );
    });

    test('rejects numerical overflow', () {
      expect(
        () => calculate(reference: GasReference.lpg, heightM: double.maxFinite),
        throwsStateError,
      );
    });
  });
}
