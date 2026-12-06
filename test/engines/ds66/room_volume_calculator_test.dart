import 'package:flutter_test/flutter_test.dart';

import 'package:cotizapro/engines/ds66/calculators/room_volume_calculator.dart';
import 'package:cotizapro/engines/ds66/models/gas_appliance.dart';

/// Synthetic appliance groups for software tests.
RoomAppliance appliance(
  double powerKw, {
  int quantity = 1,
  RoomApplianceKind kind = RoomApplianceKind.typeAOther,
}) {
  return RoomAppliance(
    appliance: GasAppliance(nominalPowerKw: powerKw, quantity: quantity),
    kind: kind,
  );
}

RoomVolumeResult calculate({
  double lengthM = 3,
  double widthM = 4,
  double heightM = 2.8,
  double powerKw = 16,
  bool inventoryComplete = true,
  Iterable<RoomAppliance>? appliances,
}) {
  return RoomVolumeCalculator.calculate(
    lengthM: lengthM,
    widthM: widthM,
    heightM: heightM,
    inventoryComplete: inventoryComplete,
    appliances: appliances ?? [appliance(powerKw)],
  );
}

void main() {
  group('RoomVolumeCalculator', () {
    test('calculates geometric and regulatory volumes', () {
      final result = calculate();

      expect(result.floorAreaM2, 12);

      expect(result.geometricVolumeM3, closeTo(33.6, 1e-9));

      expect(result.regulatoryVolumeM3, closeTo(28.8, 1e-9));

      expect(result.calculationHeightM, 2.4);
      expect(result.heightWasLimited, isTrue);
    });

    test('preserves actual heights up to 2.4 meters', () {
      for (final height in [2.0, 2.4]) {
        final result = calculate(heightM: height);

        expect(result.calculationHeightM, height);

        expect(result.regulatoryVolumeM3, result.geometricVolumeM3);

        expect(result.heightWasLimited, isFalse);
      }
    });

    test('applies Table XX up to 16 kW inclusive', () {
      for (final power in [1.0, 15.99, 16.0]) {
        final result = calculate(powerKw: power);

        expect(result.minimumVolumeM3, 8);
        expect(result.rule, RoomVolumeRule.tableXX);
      }
    });

    test('applies Table XX above 16 kW', () {
      final boundary = calculate(powerKw: 16.01);

      expect(boundary.minimumVolumeM3, closeTo(8.01, 1e-9));

      final result = calculate(powerKw: 20);

      expect(result.minimumVolumeM3, 12);
      expect(result.rule, RoomVolumeRule.tableXX);
    });

    test('applies formula f.8 to Type A heaters', () {
      final result = calculate(
        appliances: [appliance(3, kind: RoomApplianceKind.typeAHeater)],
      );

      expect(result.minimumVolumeM3, closeTo(3 / 0.093, 1e-9));

      expect(result.rule, RoomVolumeRule.formulaF8);
    });

    test('preserves the 15 cubic meter heater minimum', () {
      final result = calculate(
        appliances: [appliance(1, kind: RoomApplianceKind.typeAHeater)],
      );

      expect(result.minimumVolumeM3, 15);
    });

    test('sums Type A powers and appliance quantities', () {
      final result = calculate(
        appliances: [
          appliance(4, quantity: 2),

          appliance(3, kind: RoomApplianceKind.typeAHeater),

          appliance(20, kind: RoomApplianceKind.typeB),

          appliance(10, kind: RoomApplianceKind.typeC),
        ],
      );

      expect(result.totalInstalledPowerKw, 41);
      expect(result.typeAPowerKw, 11);

      expect(result.minimumVolumeM3, closeTo(11 / 0.093, 1e-9));

      expect(result.rule, RoomVolumeRule.formulaF8);
    });

    test('does not apply Type A formulas to Type B or C', () {
      final result = calculate(
        appliances: [
          appliance(20, kind: RoomApplianceKind.typeB),

          appliance(10, kind: RoomApplianceKind.typeC),
        ],
      );

      expect(result.totalInstalledPowerKw, 30);
      expect(result.typeAPowerKw, 0);

      expect(result.minimumVolumeM3, isNull);
      expect(result.volumeMarginM3, isNull);
      expect(result.missingVolumeM3, isNull);

      expect(result.rule, RoomVolumeRule.notApplicable);

      expect(result.status, RoomVolumeStatus.notApplicable);
    });

    test('identifies incomplete appliance information', () {
      final results = [
        calculate(appliances: []),

        calculate(inventoryComplete: false),

        calculate(
          appliances: [
            appliance(5),

            appliance(10, kind: RoomApplianceKind.unknown),
          ],
        ),
      ];

      for (final result in results) {
        expect(result.minimumVolumeM3, isNull);
        expect(result.rule, RoomVolumeRule.undetermined);

        expect(result.status, RoomVolumeStatus.incomplete);
      }
    });

    test('compares below equal and above minimum volume', () {
      final below = calculate(lengthM: 2, widthM: 2, heightM: 1.5);

      final equal = calculate(lengthM: 2, widthM: 2, heightM: 2);

      final above = calculate(lengthM: 2, widthM: 2, heightM: 2.25);

      expect(below.status, RoomVolumeStatus.belowMinimum);

      expect(below.volumeMarginM3, -2);
      expect(below.missingVolumeM3, 2);

      expect(equal.status, RoomVolumeStatus.meetsMinimum);

      expect(equal.volumeMarginM3, 0);
      expect(equal.missingVolumeM3, 0);

      expect(above.status, RoomVolumeStatus.meetsMinimum);

      expect(above.volumeMarginM3, 1);
      expect(above.missingVolumeM3, 0);
    });

    test('rejects invalid dimensions and overflow', () {
      for (final value in [
        0.0,
        -1.0,
        double.nan,
        double.infinity,
        double.negativeInfinity,
      ]) {
        expect(() => calculate(lengthM: value), throwsArgumentError);

        expect(() => calculate(widthM: value), throwsArgumentError);

        expect(() => calculate(heightM: value), throwsArgumentError);
      }

      expect(
        () => calculate(lengthM: double.maxFinite, widthM: 10),
        throwsStateError,
      );
    });

    test('preserves immutable results and source', () {
      final input = [appliance(16)];

      final result = calculate(appliances: input);

      input.clear();

      expect(result.appliances.length, 1);

      expect(() => result.appliances.clear(), throwsUnsupportedError);

      expect(result.source, RoomVolumeCalculator.regulatorySource);
    });
  });
}
