import 'package:flutter_test/flutter_test.dart';

import 'package:cotizapro/engines/ds66/calculators/room_volume_calculator.dart';
import 'package:cotizapro/engines/ds66/calculators/ventilation_calculator.dart';
import 'package:cotizapro/engines/ds66/models/gas_appliance.dart';

/// Synthetic appliance data for software verification.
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

VentilationResult calculate({
  double powerKw = 20,
  bool inventoryComplete = true,
  Iterable<RoomAppliance>? appliances,
}) {
  return VentilationCalculator.calculate(
    inventoryComplete: inventoryComplete,
    appliances: appliances ?? [appliance(powerKw)],
  );
}

void main() {
  group('VentilationCalculator', () {
    test('applies minimum areas up to 25 kW inclusive', () {
      for (final power in [1.0, 10.0, 24.99, 25.0]) {
        final result = calculate(powerKw: power);

        expect(result.directAreaCm2, 100);
        expect(result.indirectAreaCm2, 125);

        expect(result.status, VentilationStatus.calculated);

        expect(result.hasCalculatedAreas, isTrue);
      }
    });

    test('applies proportional areas above 25 kW', () {
      final boundary = calculate(powerKw: 25.01);

      expect(boundary.directAreaCm2, closeTo(100.04, 1e-9));

      expect(boundary.indirectAreaCm2, closeTo(125.05, 1e-9));

      final result = calculate(powerKw: 40);

      expect(result.directAreaCm2, 160);
      expect(result.indirectAreaCm2, 200);
    });

    test('sums Type A and B appliance powers', () {
      final result = calculate(
        appliances: [
          appliance(10, quantity: 2),

          appliance(3, kind: RoomApplianceKind.typeAHeater),

          appliance(20, kind: RoomApplianceKind.typeB),
        ],
      );

      expect(result.typeAPowerKw, 23);
      expect(result.typeBPowerKw, 20);
      expect(result.openCircuitPowerKw, 43);
      expect(result.totalInstalledPowerKw, 43);

      expect(result.hasTypeA, isTrue);
      expect(result.hasTypeB, isTrue);

      expect(result.directAreaCm2, 172);
      expect(result.indirectAreaCm2, 215);
    });

    test('excludes Type C power from Table XXI', () {
      final result = calculate(
        appliances: [
          appliance(10),

          appliance(20, kind: RoomApplianceKind.typeB),

          appliance(30, kind: RoomApplianceKind.typeC),
        ],
      );

      expect(result.totalInstalledPowerKw, 60);
      expect(result.openCircuitPowerKw, 30);

      expect(result.directAreaCm2, 120);
      expect(result.indirectAreaCm2, 150);
    });

    test('does not apply Table XXI to Type C alone', () {
      final result = calculate(
        appliances: [appliance(20, kind: RoomApplianceKind.typeC)],
      );

      expect(result.totalInstalledPowerKw, 20);
      expect(result.openCircuitPowerKw, 0);

      expect(result.directAreaCm2, isNull);
      expect(result.indirectAreaCm2, isNull);

      expect(result.status, VentilationStatus.notApplicable);

      expect(result.hasCalculatedAreas, isFalse);
    });

    test('identifies incomplete appliance inventories', () {
      final results = [
        calculate(appliances: []),

        calculate(inventoryComplete: false),

        calculate(
          appliances: [
            appliance(10),

            appliance(20, kind: RoomApplianceKind.unknown),
          ],
        ),
      ];

      for (final result in results) {
        expect(result.directAreaCm2, isNull);
        expect(result.indirectAreaCm2, isNull);

        expect(result.status, VentilationStatus.incomplete);

        expect(
          result.referenceDuctSectionCm2(
            route: VentilationRoute.direct,
            ductLengthM: 4,
          ),
          isNull,
        );
      }
    });

    test('preserves base area for ducts up to 3 meters', () {
      final result = calculate(powerKw: 30);

      for (final length in [0.0, 1.0, 2.99, 3.0]) {
        expect(
          result.referenceDuctSectionCm2(
            route: VentilationRoute.direct,
            ductLengthM: length,
          ),
          120,
        );

        expect(
          result.referenceDuctSectionCm2(
            route: VentilationRoute.indirect,
            ductLengthM: length,
          ),
          150,
        );
      }
    });

    test('increases duct section by 50 percent above 3 meters', () {
      final result = calculate(powerKw: 30);

      for (final length in [3.01, 4.0, 10.0]) {
        expect(
          result.referenceDuctSectionCm2(
            route: VentilationRoute.direct,
            ductLengthM: length,
          ),
          180,
        );

        expect(
          result.referenceDuctSectionCm2(
            route: VentilationRoute.indirect,
            ductLengthM: length,
          ),
          225,
        );
      }

      // Base opening references remain unchanged.
      expect(result.directAreaCm2, 120);
      expect(result.indirectAreaCm2, 150);
    });

    test('rejects invalid duct lengths', () {
      final result = calculate();

      for (final length in [
        -1.0,
        double.nan,
        double.infinity,
        double.negativeInfinity,
      ]) {
        expect(
          () => result.referenceDuctSectionCm2(
            route: VentilationRoute.direct,
            ductLengthM: length,
          ),
          throwsArgumentError,
        );
      }
    });

    test('calculates unobstructed grille area', () {
      expect(
        VentilationCalculator.freeAreaCm2(
          grossAreaCm2: 200,
          obstructedAreaCm2: 50,
        ),
        150,
      );

      expect(
        VentilationCalculator.freeAreaCm2(
          grossAreaCm2: 200,
          obstructedAreaCm2: 0,
        ),
        200,
      );

      expect(
        VentilationCalculator.freeAreaCm2(
          grossAreaCm2: 200,
          obstructedAreaCm2: 200,
        ),
        0,
      );

      for (final obstruction in [-1.0, 201.0, double.nan, double.infinity]) {
        expect(
          () => VentilationCalculator.freeAreaCm2(
            grossAreaCm2: 200,
            obstructedAreaCm2: obstruction,
          ),
          throwsArgumentError,
        );
      }

      expect(
        () => VentilationCalculator.freeAreaCm2(
          grossAreaCm2: 0,
          obstructedAreaCm2: 0,
        ),
        throwsArgumentError,
      );
    });

    test('calculates formula f.9 additional area', () {
      expect(
        VentilationCalculator.extractorAdditionalAreaCm2(
          maximumExtractionFlowM3h: 0,
        ),
        0,
      );

      expect(
        VentilationCalculator.extractorAdditionalAreaCm2(
          maximumExtractionFlowM3h: 36,
        ),
        closeTo(100, 1e-9),
      );

      expect(
        VentilationCalculator.extractorAdditionalAreaCm2(
          maximumExtractionFlowM3h: 180,
        ),
        closeTo(500, 1e-9),
      );

      for (final flow in [-1.0, double.nan, double.infinity]) {
        expect(
          () => VentilationCalculator.extractorAdditionalAreaCm2(
            maximumExtractionFlowM3h: flow,
          ),
          throwsArgumentError,
        );
      }

      expect(
        () => VentilationCalculator.extractorAdditionalAreaCm2(
          maximumExtractionFlowM3h: double.maxFinite,
        ),
        throwsStateError,
      );
    });

    test('preserves immutable results and evaluation scope', () {
      final input = [appliance(20)];

      final result = calculate(appliances: input);

      input.clear();

      expect(result.appliances.length, 1);

      expect(() => result.appliances.clear(), throwsUnsupportedError);

      expect(result.areaFor(VentilationRoute.direct), 100);

      expect(result.areaFor(VentilationRoute.indirect), 125);

      expect(result.requiresLayoutEvaluation, isTrue);

      expect(result.source, VentilationCalculator.regulatorySource);
    });
  });
}
