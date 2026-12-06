import 'package:flutter_test/flutter_test.dart';

import 'package:cotizapro/engines/ds66/calculators/equivalent_length_calculator.dart';
import 'package:cotizapro/engines/ds66/calculators/network_constraint_evaluator.dart';
import 'package:cotizapro/engines/ds66/calculators/network_pressure_calculator.dart';
import 'package:cotizapro/engines/ds66/models/gas_appliance.dart';
import 'package:cotizapro/engines/ds66/models/gas_network.dart';
import 'package:cotizapro/engines/ds66/models/gas_properties.dart';
import 'package:cotizapro/engines/ds66/tables/gas_properties_table.dart';
import 'package:cotizapro/engines/ds66/tables/pipe_reference_table.dart';

/// Synthetic fixtures for software verification only.
NetworkPressureResult createPressureResult({
  List<double> powersKw = const [1.0],
  double supplyPressurePa = 2000,
  double physicalLengthM = 10,
  double elevationM = 0,
  bool explicitElevations = true,
  GasReference reference = GasReference.naturalGasRegionsVAndMetropolitan,
}) {
  final network = GasNetwork(
    supplyNodeId: 'R',
    nodes: [
      GasNetworkNode(id: 'R'),
      GasNetworkNode(
        id: 'A',
        appliances: [
          for (final power in powersKw)
            GasAppliance(nominalPowerKw: power, quantity: 1),
        ],
      ),
    ],
    segments: [GasNetworkSegment(id: 'T1', fromNodeId: 'R', toNodeId: 'A')],
  );

  final lengths = {
    'T1': EquivalentLengthCalculator.calculate(
      pipeSeries: ReferencePipeSeries.copperTypeL,
      nominalSize: PipeNominalSize.inch1_2,
      physicalLengthM: physicalLengthM,
      inventoryComplete: true,
      accessories: const [],
    ),
  };

  final gas = GasPropertiesTable.get(reference);

  if (!explicitElevations) {
    return NetworkPressureCalculator.calculateFullDemand(
      network: network,
      gas: gas,
      supplyGaugePressurePa: supplyPressurePa,
      lengthsBySegment: lengths,
    );
  }

  return NetworkPressureCalculator.calculateFullDemandWithElevations(
    network: network,
    gas: gas,
    supplyGaugePressurePa: supplyPressurePa,
    lengthsBySegment: lengths,
    elevationsByNodeM: {'R': 0, 'A': elevationM},
  );
}

AppliancePressureRequirement createRequirement(
  NetworkPressureResult result, {
  int index = 0,
  double? minimum = 1800,
  double? maximum = 2200,
  GasType? gasType,
  String source = 'Synthetic appliance test data',
}) {
  final node = result.topology.network.nodes.firstWhere(
    (node) => node.id == 'A',
  );

  return AppliancePressureRequirement(
    appliance: node.appliances[index],
    gasType: gasType ?? result.gas.type,
    minimumPressurePa: minimum,
    maximumPressurePa: maximum,
    source: source,
  );
}

NetworkConstraintResult evaluate(
  NetworkPressureResult result,
  List<AppliancePressureRequirement?> requirements,
) {
  return NetworkConstraintEvaluator.evaluate(
    pressureResult: result,
    requirementsByNode: {'A': requirements},
  );
}

void main() {
  group('NetworkConstraintEvaluator', () {
    test('satisfies all implemented checks', () {
      final pressure = createPressureResult();

      final result = evaluate(pressure, [createRequirement(pressure)]);

      expect(result.status, NetworkConstraintStatus.withinCheckedLimits);

      expect(
        result.applianceResults.single.checks.values,
        everyElement(ConstraintCheckStatus.met),
      );

      expect(result.elevationCheck, ConstraintCheckStatus.met);

      expect(result.networkPressureRangeCheck, ConstraintCheckStatus.met);
    });

    test('requires pressure strictly above the minimum', () {
      final pressure = createPressureResult();
      final available = pressure.remainingPressureByNodePa['A']!;

      final result = evaluate(pressure, [
        createRequirement(pressure, minimum: available),
      ]);

      expect(
        result.applianceResults.single.checks[AppliancePressureRule
            .minimumPressure],
        ConstraintCheckStatus.notMet,
      );

      expect(result.status, NetworkConstraintStatus.outsideCheckedLimits);
    });

    test('checks the documented maximum pressure', () {
      final pressure = createPressureResult();
      final available = pressure.remainingPressureByNodePa['A']!;

      final equal = evaluate(pressure, [
        createRequirement(pressure, maximum: available),
      ]);

      expect(
        equal.applianceResults.single.checks[AppliancePressureRule
            .maximumPressure],
        ConstraintCheckStatus.met,
      );

      final exceeded = evaluate(pressure, [
        createRequirement(pressure, maximum: available - 1),
      ]);

      expect(
        exceeded.applianceResults.single.checks[AppliancePressureRule
            .maximumPressure],
        ConstraintCheckStatus.notMet,
      );

      expect(exceeded.status, NetworkConstraintStatus.outsideCheckedLimits);
    });

    test('preserves missing requirements as unknown', () {
      final pressure = createPressureResult();

      final missing = NetworkConstraintEvaluator.evaluate(
        pressureResult: pressure,
        requirementsByNode: const {},
      );

      final explicitNull = evaluate(pressure, [null]);

      for (final result in [missing, explicitNull]) {
        expect(result.status, NetworkConstraintStatus.incomplete);

        expect(
          result.applianceResults.single.checks[AppliancePressureRule
              .minimumPressure],
          ConstraintCheckStatus.unknown,
        );
      }
    });

    test('does not assume a missing maximum pressure', () {
      final pressure = createPressureResult();

      final result = evaluate(pressure, [
        createRequirement(pressure, maximum: null),
      ]);

      final checks = result.applianceResults.single.checks;

      expect(
        checks[AppliancePressureRule.minimumPressure],
        ConstraintCheckStatus.met,
      );

      expect(
        checks[AppliancePressureRule.maximumPressure],
        ConstraintCheckStatus.unknown,
      );

      expect(result.status, NetworkConstraintStatus.incomplete);
    });

    test('rejects incompatible appliance gas data', () {
      final pressure = createPressureResult();

      final result = evaluate(pressure, [
        createRequirement(pressure, gasType: GasType.lpg),
      ]);

      final checks = result.applianceResults.single.checks;

      expect(
        checks[AppliancePressureRule.gasType],
        ConstraintCheckStatus.notMet,
      );

      expect(
        checks[AppliancePressureRule.minimumPressure],
        ConstraintCheckStatus.unknown,
      );

      expect(result.status, NetworkConstraintStatus.outsideCheckedLimits);
    });

    test('requires explicit network elevations', () {
      final pressure = createPressureResult(explicitElevations: false);

      final result = evaluate(pressure, [createRequirement(pressure)]);

      expect(result.elevationCheck, ConstraintCheckStatus.unknown);

      expect(result.status, NetworkConstraintStatus.incomplete);
    });

    test('requires review for conflicting loss comparisons', () {
      final pressure = createPressureResult(
        powersKw: const [10],
        physicalLengthM: 40,
        elevationM: 30,
      );

      final result = evaluate(pressure, [createRequirement(pressure)]);

      final availability = pressure.resultsBySegment['T1']!.availability!;

      expect(availability.frictionExceedsReferenceLimit, isTrue);

      expect(availability.netDropExceedsReferenceLimit, isFalse);

      expect(
        result.applianceResults.single.checks[AppliancePressureRule
            .referencePressureLoss],
        ConstraintCheckStatus.reviewRequired,
      );

      expect(result.status, NetworkConstraintStatus.incomplete);
    });

    test('detects exceeded reference loss limits', () {
      final pressure = createPressureResult(
        powersKw: const [10],
        physicalLengthM: 40,
      );

      final result = evaluate(pressure, [createRequirement(pressure)]);

      expect(
        result.applianceResults.single.checks[AppliancePressureRule
            .referencePressureLoss],
        ConstraintCheckStatus.notMet,
      );

      expect(result.status, NetworkConstraintStatus.outsideCheckedLimits);
    });

    test('detects exhausted network pressure', () {
      final pressure = createPressureResult(
        powersKw: const [20],
        supplyPressurePa: 100,
      );

      final result = evaluate(pressure, [createRequirement(pressure)]);

      expect(result.networkPressureRangeCheck, ConstraintCheckStatus.notMet);

      expect(result.applianceResults.single.estimatedPressurePa, isNull);

      expect(result.status, NetworkConstraintStatus.outsideCheckedLimits);
    });

    test('rejects unknown nodes and mismatched counts', () {
      final pressure = createPressureResult();

      expect(
        () => NetworkConstraintEvaluator.evaluate(
          pressureResult: pressure,
          requirementsByNode: {
            'unknown': [createRequirement(pressure)],
          },
        ),
        throwsArgumentError,
      );

      expect(() => evaluate(pressure, []), throwsArgumentError);

      expect(() => evaluate(pressure, [null, null]), throwsArgumentError);
    });

    test('rejects requirements associated with another appliance', () {
      final pressure = createPressureResult();
      final another = createPressureResult();

      expect(
        () => evaluate(pressure, [createRequirement(another)]),
        throwsArgumentError,
      );
    });

    test('validates documented pressure requirements', () {
      final pressure = createPressureResult();

      for (final value in [
        0.0,
        -1.0,
        double.nan,
        double.infinity,
        double.negativeInfinity,
      ]) {
        expect(
          () => createRequirement(pressure, minimum: value),
          throwsArgumentError,
        );

        expect(
          () => createRequirement(pressure, maximum: value),
          throwsArgumentError,
        );
      }

      expect(
        () => createRequirement(pressure, minimum: 2200, maximum: 1800),
        throwsArgumentError,
      );

      expect(
        () => createRequirement(pressure, minimum: 2000, maximum: 2000),
        throwsArgumentError,
      );

      expect(
        () => createRequirement(pressure, minimum: null, maximum: null),
        throwsArgumentError,
      );

      expect(
        () => createRequirement(pressure, source: ' '),
        throwsArgumentError,
      );
    });

    test('preserves immutable evaluation results', () {
      final pressure = createPressureResult();

      final result = evaluate(pressure, [createRequirement(pressure)]);

      expect(() => result.applianceResults.clear(), throwsUnsupportedError);

      expect(
        () => result.applianceResults.single.checks.clear(),
        throwsUnsupportedError,
      );
    });

    test('evaluates multiple appliance groups separately', () {
      final pressure = createPressureResult(powersKw: const [1, 2]);

      final result = evaluate(pressure, [
        createRequirement(pressure, index: 0),
        createRequirement(pressure, index: 1, minimum: 2000, maximum: 2200),
      ]);

      expect(result.applianceResults.length, 2);

      expect(
        result.applianceResults[0].status,
        NetworkConstraintStatus.withinCheckedLimits,
      );

      expect(
        result.applianceResults[1].status,
        NetworkConstraintStatus.outsideCheckedLimits,
      );

      expect(result.status, NetworkConstraintStatus.outsideCheckedLimits);
    });
  });
}
