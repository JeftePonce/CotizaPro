import 'package:flutter_test/flutter_test.dart';

import 'package:cotizapro/engines/ds66/calculators/room_technical_evaluator.dart';
import 'package:cotizapro/engines/ds66/calculators/room_volume_calculator.dart';
import 'package:cotizapro/engines/ds66/calculators/ventilation_calculator.dart';
import 'package:cotizapro/engines/ds66/models/gas_appliance.dart';

/// Synthetic appliance data for software tests.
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

RoomTechnicalResult evaluate({
  String roomId = 'R1',
  double lengthM = 3,
  double widthM = 4,
  double heightM = 2.8,
  bool inventoryComplete = true,
  Iterable<RoomAppliance>? appliances,
}) {
  return RoomTechnicalEvaluator.evaluate(
    roomId: roomId,
    lengthM: lengthM,
    widthM: widthM,
    heightM: heightM,
    inventoryComplete: inventoryComplete,
    appliances:
        appliances ??
        [appliance(10), appliance(20, kind: RoomApplianceKind.typeB)],
  );
}

void main() {
  group('RoomTechnicalEvaluator', () {
    test('integrates volume and ventilation calculations', () {
      final result = evaluate();

      expect(result.roomId, 'R1');
      expect(result.inventoryComplete, isTrue);
      expect(result.appliances.length, 2);

      expect(result.totalInstalledPowerKw, 30);

      expect(result.volume.geometricVolumeM3, closeTo(33.6, 1e-9));

      expect(result.volume.regulatoryVolumeM3, closeTo(28.8, 1e-9));

      expect(result.volume.minimumVolumeM3, 8);

      expect(result.ventilation.directAreaCm2, 120);
      expect(result.ventilation.indirectAreaCm2, 150);

      expect(result.status, RoomTechnicalStatus.referenceResultsAvailable);

      expect(result.hasVentilationReference, isTrue);
      expect(result.hasVolumeDeficit, isFalse);
    });

    test('preserves a detected volume deficit', () {
      final result = evaluate(lengthM: 2, widthM: 2, heightM: 1.5);

      expect(result.volume.regulatoryVolumeM3, 6);

      expect(result.volume.missingVolumeM3, 2);

      expect(result.status, RoomTechnicalStatus.volumeBelowMinimum);

      expect(result.hasVolumeDeficit, isTrue);

      // Ventilation references remain available
      // even when a volume deficit is detected.
      expect(result.hasVentilationReference, isTrue);
    });

    test('detects unknown appliance classification', () {
      final result = evaluate(
        appliances: [
          appliance(10),
          appliance(20, kind: RoomApplianceKind.unknown),
        ],
      );

      expect(result.status, RoomTechnicalStatus.incomplete);

      expect(result.hasIncompleteInformation, isTrue);

      expect(result.volume.minimumVolumeM3, isNull);
      expect(result.ventilation.directAreaCm2, isNull);
    });

    test('preserves incomplete inventory status', () {
      final result = evaluate(inventoryComplete: false);

      expect(result.inventoryComplete, isFalse);

      expect(result.volume.status, RoomVolumeStatus.incomplete);

      expect(result.ventilation.status, VentilationStatus.incomplete);

      expect(result.hasIncompleteInformation, isTrue);
    });

    test('does not interpret an empty inventory as approval', () {
      final result = evaluate(appliances: []);

      expect(result.appliances, isEmpty);
      expect(result.totalInstalledPowerKw, 0);

      expect(result.status, RoomTechnicalStatus.incomplete);

      expect(result.canIssueInstallationApproval, isFalse);
    });

    test('preserves not-applicable Type C results', () {
      final result = evaluate(
        appliances: [appliance(20, kind: RoomApplianceKind.typeC)],
      );

      expect(result.volume.status, RoomVolumeStatus.notApplicable);

      expect(result.ventilation.status, VentilationStatus.notApplicable);

      expect(result.hasVentilationReference, isFalse);

      expect(result.canIssueInstallationApproval, isFalse);
    });

    test('preserves ventilation references for Type B', () {
      final result = evaluate(
        appliances: [appliance(30, kind: RoomApplianceKind.typeB)],
      );

      expect(result.volume.status, RoomVolumeStatus.notApplicable);

      expect(result.ventilation.status, VentilationStatus.calculated);

      expect(result.ventilation.directAreaCm2, 120);

      expect(result.status, RoomTechnicalStatus.referenceResultsAvailable);
    });

    test('preserves immutable appliance inventories', () {
      final input = [
        appliance(10),
        appliance(20, kind: RoomApplianceKind.typeB),
      ];

      final result = evaluate(appliances: input);

      input.clear();

      expect(result.appliances.length, 2);
      expect(result.volume.appliances.length, 2);
      expect(result.ventilation.appliances.length, 2);

      expect(() => result.appliances.clear(), throwsUnsupportedError);

      expect(
        () => result.ventilation.appliances.clear(),
        throwsUnsupportedError,
      );
    });

    test('reads the original iterable only once', () {
      var iterationCount = 0;

      Iterable<RoomAppliance> input() sync* {
        iterationCount++;

        yield appliance(10);

        yield appliance(20, kind: RoomApplianceKind.typeB);
      }

      final result = evaluate(appliances: input());

      expect(iterationCount, 1);

      expect(
        result.volume.totalInstalledPowerKw,
        result.ventilation.totalInstalledPowerKw,
      );

      expect(result.totalInstalledPowerKw, 30);

      expect(
        identical(
          result.volume.appliances.first,
          result.ventilation.appliances.first,
        ),
        isTrue,
      );
    });

    test('preserves sources and pending checks', () {
      final result = evaluate();

      expect(result.sources, [
        RoomVolumeCalculator.regulatorySource,
        VentilationCalculator.regulatorySource,
      ]);

      expect(result.pendingChecks, PendingRoomCheck.values);

      expect(result.canIssueInstallationApproval, isFalse);

      expect(() => result.sources.clear(), throwsUnsupportedError);

      expect(() => result.pendingChecks.clear(), throwsUnsupportedError);
    });

    test('validates identifiers and room dimensions', () {
      expect(evaluate(roomId: ' R1 ').roomId, 'R1');

      expect(() => evaluate(roomId: ''), throwsArgumentError);

      expect(() => evaluate(roomId: '   '), throwsArgumentError);

      expect(() => evaluate(lengthM: 0), throwsArgumentError);

      expect(() => evaluate(heightM: double.nan), throwsArgumentError);
    });
  });
}
