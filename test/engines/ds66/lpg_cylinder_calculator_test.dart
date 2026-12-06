import 'package:flutter_test/flutter_test.dart';

import 'package:cotizapro/engines/ds66/calculators/lpg_cylinder_calculator.dart';
import 'package:cotizapro/engines/ds66/tables/lpg_cylinder_table.dart';

LpgVaporizationResult vaporization({
  double powerKw = 30,
  double temperatureC = 5,
  LpgCylinderType type = LpgCylinderType.kg45,
  ConsumptionRegime regime = ConsumptionRegime.intermittent,
}) {
  return LpgCylinderCalculator.calculateVaporization(
    installedPowerKw: powerKw,
    cylinderType: type,
    regime: regime,
    temperatureC: temperatureC,
  );
}

LpgCylinderResult residential({
  double powerKw = 30,
  double temperatureC = 5,
  double areaM2 = 65,
  LpgCylinderType type = LpgCylinderType.kg45,
  DomesticApplianceProfile profile =
      DomesticApplianceProfile.waterHeaterAndCooker,
}) {
  return LpgCylinderCalculator.calculateResidential(
    installedPowerKw: powerKw,
    cylinderType: type,
    regime: ConsumptionRegime.intermittent,
    temperatureC: temperatureC,
    builtAreaM2: areaM2,
    applianceProfile: profile,
  );
}

void main() {
  group('LpgCylinderTable', () {
    test('preserves all 32 Table XVIII values', () {
      const expected = {
        15: [44, 38, 20, 17],
        10: [41, 35, 19, 16],
        5: [37, 31, 17, 14],
        0: [34, 28, 16, 13],
        -5: [30, 24, 15, 12],
        -10: [28, 21, 14, 10],
        -15: [23, 16, 12, 8],
        -20: [17, 10, 9, 6],
      };

      for (final row in expected.entries) {
        var index = 0;

        for (final type in [LpgCylinderType.kg45, LpgCylinderType.kg15]) {
          for (final regime in [
            ConsumptionRegime.intermittent,
            ConsumptionRegime.continuous,
          ]) {
            expect(
              LpgCylinderTable.vaporizationKw(
                cylinderType: type,
                regime: regime,
                temperatureC: row.key,
              ),
              row.value[index++],
            );
          }
        }
      }
    });

    test('preserves Table XVI area boundaries', () {
      expect(
        LpgCylinderTable.consumptionLevel(49.99),
        DomesticConsumptionLevel.low,
      );

      expect(
        LpgCylinderTable.consumptionLevel(50),
        DomesticConsumptionLevel.medium,
      );

      expect(
        LpgCylinderTable.consumptionLevel(75),
        DomesticConsumptionLevel.medium,
      );

      expect(
        LpgCylinderTable.consumptionLevel(75.01),
        DomesticConsumptionLevel.high,
      );
    });

    test('contains all 23 documented consumption rows', () {
      var documentedRows = 0;
      var documentedValues = 0;

      for (final profile in DomesticApplianceProfile.values) {
        for (final level in DomesticConsumptionLevel.values) {
          final values = [
            for (final temperature in LpgCylinderTable.consumptionTemperaturesC)
              LpgCylinderTable.dailyConsumptionKwh(
                profile: profile,
                level: level,
                temperatureC: temperature,
              ),
          ];

          if (values.any((value) => value != null)) {
            documentedRows++;

            expect(values.every((value) => value != null && value > 0), isTrue);

            documentedValues += values.length;
          }
        }
      }

      expect(documentedRows, 23);
      expect(documentedValues, 161);
    });

    test('preserves selected Table XVII source values', () {
      expect(
        LpgCylinderTable.dailyConsumptionKwh(
          profile: DomesticApplianceProfile.waterHeaterAndCooker,
          level: DomesticConsumptionLevel.medium,
          temperatureC: 5,
        ),
        16.3,
      );

      expect(
        LpgCylinderTable.dailyConsumptionKwh(
          profile: DomesticApplianceProfile.spaceHeaterTwoWaterHeatersAndCooker,
          level: DomesticConsumptionLevel.high,
          temperatureC: -5,
        ),
        96.1,
      );

      expect(
        LpgCylinderTable.dailyConsumptionKwh(
          profile:
              DomesticApplianceProfile.twoSpaceHeatersTwoWaterHeatersAndCooker,
          level: DomesticConsumptionLevel.high,
          temperatureC: -20,
        ),
        166.3,
      );
    });

    test('uses explicitly colder temperature rows', () {
      expect(LpgCylinderTable.resolveVaporizationTemperature(7), 5);

      expect(LpgCylinderTable.resolveVaporizationTemperature(-2), -5);

      expect(LpgCylinderTable.resolveVaporizationTemperature(15), 15);

      expect(LpgCylinderTable.resolveConsumptionTemperature(15), 10);

      expect(LpgCylinderTable.resolveConsumptionTemperature(-20), -20);
    });
  });

  group('LpgCylinderCalculator', () {
    test('rounds vaporization quantities upward', () {
      expect(vaporization(powerKw: 37).requiredCylinders, 1);

      expect(vaporization(powerKw: 37.01).requiredCylinders, 2);

      expect(vaporization(powerKw: 74).requiredCylinders, 2);
    });

    test('distinguishes intermittent and continuous use', () {
      final intermittent = vaporization(powerKw: 35);

      final continuous = vaporization(
        powerKw: 35,
        regime: ConsumptionRegime.continuous,
      );

      expect(intermittent.requiredCylinders, 1);
      expect(continuous.requiredCylinders, 2);

      expect(continuous.vaporizationPerCylinderKw, 31);
    });

    test('combines both criteria and equal reserve inventory', () {
      final result = residential();

      expect(result.dailyConsumptionKwh, 16.3);
      expect(result.cylindersByVaporization, 1);
      expect(result.cylindersByConsumption, 1);

      expect(result.operatingCylinders, 1);
      expect(result.reserveCylinders, 1);
      expect(result.totalCalculatedCylinders, 2);

      expect(result.governingCriterion, CylinderSizingCriterion.both);
    });

    test('selects consumption when it requires more cylinders', () {
      final result = residential(
        powerKw: 30,
        temperatureC: 0,
        areaM2: 100,
        profile:
            DomesticApplianceProfile.twoSpaceHeatersTwoWaterHeatersAndCooker,
      );

      expect(result.dailyConsumptionKwh, 82.6);
      expect(result.cylindersByVaporization, 1);
      expect(result.cylindersByConsumption, 3);

      expect(result.operatingCylinders, 3);
      expect(result.reserveCylinders, 3);
      expect(result.totalCalculatedCylinders, 6);

      expect(result.governingCriterion, CylinderSizingCriterion.consumption);
    });

    test('selects vaporization when it requires more cylinders', () {
      final result = residential(powerKw: 80);

      expect(result.cylindersByVaporization, 3);
      expect(result.cylindersByConsumption, 1);
      expect(result.totalCalculatedCylinders, 6);

      expect(result.governingCriterion, CylinderSizingCriterion.vaporization);
    });

    test('flags Type 15 individual capacity review', () {
      final result = residential(type: LpgCylinderType.kg15, powerKw: 25);

      expect(result.cylindersByVaporization, 2);

      expect(result.vaporization.requiresType15CapacityReview, isTrue);

      expect(result.vaporization.exceedsType15SimultaneousLimit, isFalse);

      expect(result.inventoryWithinCheckedScope, isNull);
    });

    test('detects Type 15 simultaneous discharge limit', () {
      final result = residential(type: LpgCylinderType.kg15, powerKw: 40);

      expect(result.cylindersByVaporization, 3);

      expect(result.vaporization.exceedsType15SimultaneousLimit, isTrue);

      expect(result.requiresAdditionalCapacityReview, isTrue);
      expect(result.inventoryWithinCheckedScope, isNull);
    });

    test('rejects unsupported profiles and temperatures', () {
      expect(
        () => residential(
          areaM2: 40,
          profile: DomesticApplianceProfile.twoWaterHeatersAndCooker,
        ),
        throwsUnsupportedError,
      );

      for (final temperature in [-21.0, 16.0]) {
        expect(
          () => residential(temperatureC: temperature),
          throwsUnsupportedError,
        );
      }
    });

    test('rejects invalid numerical inputs and overflow', () {
      for (final value in [
        0.0,
        -1.0,
        double.nan,
        double.infinity,
        double.negativeInfinity,
      ]) {
        expect(() => residential(powerKw: value), throwsArgumentError);

        expect(() => residential(areaM2: value), throwsArgumentError);
      }

      expect(() => residential(temperatureC: double.nan), throwsArgumentError);

      expect(() => vaporization(powerKw: double.maxFinite), throwsStateError);
    });
  });
}
