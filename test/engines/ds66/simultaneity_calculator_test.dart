import 'package:flutter_test/flutter_test.dart';

import 'package:cotizapro/engines/ds66/calculators/simultaneity_calculator.dart';
import 'package:cotizapro/engines/ds66/tables/simultaneity_table.dart';

void main() {
  group('SimultaneityTable', () {
    // Expected values from DS66, Table VII.
    // Format: minimum, maximum, Co, Ca-Co, Ca-Co-E, Other.
    const expectedRows = <List<num>>[
      [1, 1, 1.00, 1.00, 1.00, 1.00],
      [2, 2, 0.90, 0.82, 0.84, 0.93],
      [3, 3, 0.73, 0.63, 0.67, 0.76],
      [4, 4, 0.64, 0.54, 0.59, 0.66],
      [5, 5, 0.58, 0.48, 0.54, 0.61],
      [6, 6, 0.54, 0.43, 0.49, 0.57],
      [7, 7, 0.50, 0.40, 0.46, 0.54],
      [8, 8, 0.48, 0.38, 0.45, 0.51],
      [9, 9, 0.46, 0.36, 0.43, 0.49],
      [10, 10, 0.44, 0.34, 0.41, 0.48],
      [11, 15, 0.40, 0.31, 0.38, 0.44],
      [16, 20, 0.36, 0.27, 0.35, 0.40],
      [21, 30, 0.32, 0.24, 0.32, 0.38],
      [31, 44, 0.28, 0.21, 0.29, 0.35],
      [45, 58, 0.26, 0.19, 0.28, 0.32],
      [59, 72, 0.24, 0.18, 0.27, 0.31],
      [73, 86, 0.23, 0.17, 0.26, 0.30],
      [87, 100, 0.22, 0.16, 0.25, 0.29],
      [101, 133, 0.20, 0.15, 0.24, 0.28],
      [134, 166, 0.19, 0.14, 0.23, 0.27],
      [167, 200, 0.18, 0.13, 0.22, 0.26],
    ];

    const combinations = [
      ApplianceCombination.cooker,
      ApplianceCombination.waterHeaterAndCooker,
      ApplianceCombination.waterHeaterCookerAndSpaceHeater,
      ApplianceCombination.other,
    ];

    for (final row in expectedRows) {
      final min = row[0].toInt();
      final max = row[1].toInt();

      test('matches regulatory range $min to $max', () {
        for (var count = min; count <= max; count++) {
          final range = SimultaneityTable.rangeFor(count);

          expect(range, isNotNull);
          expect(range!.minInstallations, min);
          expect(range.maxInstallations, max);

          for (var index = 0; index < combinations.length; index++) {
            expect(
              SimultaneityTable.factorFor(
                installationCount: count,
                combination: combinations[index],
              ),
              row[index + 2].toDouble(),
            );
          }
        }
      });
    }

    test('covers all 200 documented installations', () {
      for (var count = 1; count <= 200; count++) {
        for (final combination in combinations) {
          final factor = SimultaneityTable.factorFor(
            installationCount: count,
            combination: combination,
          );

          expect(
            factor,
            allOf(isNotNull, greaterThan(0), lessThanOrEqualTo(1)),
          );
        }
      }
    });

    test('returns null outside the documented range', () {
      for (final count in [-1, 0, 201, 500]) {
        expect(SimultaneityTable.rangeFor(count), isNull);

        for (final combination in combinations) {
          expect(
            SimultaneityTable.factorFor(
              installationCount: count,
              combination: combination,
            ),
            isNull,
          );
        }
      }
    });

    test('does not interpolate within intervals', () {
      final first = SimultaneityTable.factorFor(
        installationCount: 11,
        combination: ApplianceCombination.cooker,
      );

      final last = SimultaneityTable.factorFor(
        installationCount: 15,
        combination: ApplianceCombination.cooker,
      );

      expect(first, last);
    });
  });

  group('SimultaneityCalculator', () {
    test('preserves installed power for full demand', () {
      final result = SimultaneityCalculator.fullDemand(installedPowerKw: 50);

      expect(result.installedPowerKw, 50);
      expect(result.calculatedPowerKw, 50);
      expect(result.factor, 1.0);
      expect(result.hasReduction, isFalse);
      expect(result.installationCount, isNull);
      expect(result.combination, isNull);
      expect(result.method, DemandCalculationMethod.fullDemand);
      expect(result.source, SimultaneityCalculator.fullDemandSource);
    });

    test('calculates synthetic residential matrix demand', () {
      final result = SimultaneityCalculator.residentialMatrix(
        installedPowerKw: 100,
        installationCount: 2,
        combination: ApplianceCombination.cooker,
      );

      expect(result.installedPowerKw, 100);
      expect(result.factor, 0.90);
      expect(result.calculatedPowerKw, closeTo(90, 1e-9));
      expect(result.hasReduction, isTrue);
      expect(result.installationCount, 2);
      expect(result.combination, ApplianceCombination.cooker);
      expect(result.method, DemandCalculationMethod.residentialMatrix);
      expect(result.source, SimultaneityTable.regulatorySource);
    });

    test('rejects invalid residential installation counts', () {
      for (final count in [-1, 0, 1]) {
        expect(
          () => SimultaneityCalculator.residentialMatrix(
            installedPowerKw: 100,
            installationCount: count,
            combination: ApplianceCombination.cooker,
          ),
          throwsArgumentError,
        );
      }
    });

    test('rejects unsupported installation counts', () {
      expect(
        () => SimultaneityCalculator.residentialMatrix(
          installedPowerKw: 100,
          installationCount: 201,
          combination: ApplianceCombination.other,
        ),
        throwsUnsupportedError,
      );
    });

    test('rejects invalid installed power', () {
      for (final power in [
        -1.0,
        0.0,
        double.nan,
        double.infinity,
        double.negativeInfinity,
      ]) {
        expect(
          () => SimultaneityCalculator.fullDemand(installedPowerKw: power),
          throwsArgumentError,
        );

        expect(
          () => SimultaneityCalculator.residentialMatrix(
            installedPowerKw: power,
            installationCount: 5,
            combination: ApplianceCombination.cooker,
          ),
          throwsArgumentError,
        );
      }
    });
  });
}
