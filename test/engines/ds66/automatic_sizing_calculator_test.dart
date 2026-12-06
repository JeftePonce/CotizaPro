import 'package:flutter_test/flutter_test.dart';

import 'package:cotizapro/engines/ds66/calculators/automatic_sizing_calculator.dart';
import 'package:cotizapro/engines/ds66/calculators/equivalent_length_calculator.dart';
import 'package:cotizapro/engines/ds66/calculators/network_constraint_evaluator.dart';
import 'package:cotizapro/engines/ds66/models/accessory_length.dart';
import 'package:cotizapro/engines/ds66/models/gas_appliance.dart';
import 'package:cotizapro/engines/ds66/models/gas_network.dart';
import 'package:cotizapro/engines/ds66/models/gas_properties.dart';
import 'package:cotizapro/engines/ds66/tables/gas_properties_table.dart';
import 'package:cotizapro/engines/ds66/tables/pipe_reference_table.dart';

const smallSize = PipeNominalSize.inch1_2;
const largeSize = PipeNominalSize.inch3_4;

/// Synthetic network for software verification only.
GasNetwork createNetwork({double powerKw = 20, bool twoSegments = false}) {
  return GasNetwork(
    supplyNodeId: 'R',
    nodes: [
      GasNetworkNode(id: 'R'),
      if (twoSegments) GasNetworkNode(id: 'B'),
      GasNetworkNode(
        id: 'A',
        appliances: [GasAppliance(nominalPowerKw: powerKw, quantity: 1)],
      ),
    ],
    segments: [
      GasNetworkSegment(
        id: 'T1',
        fromNodeId: 'R',
        toNodeId: twoSegments ? 'B' : 'A',
      ),
      if (twoSegments)
        GasNetworkSegment(id: 'T2', fromNodeId: 'B', toNodeId: 'A'),
    ],
  );
}

EquivalentLengthResult createCandidate(
  PipeNominalSize size, {
  double physicalLengthM = 10,
  ReferencePipeSeries series = ReferencePipeSeries.copperTypeL,
  int accessoryQuantity = 0,
  double equivalentLengthM = 0.5,
}) {
  return EquivalentLengthCalculator.calculate(
    pipeSeries: series,
    nominalSize: size,
    physicalLengthM: physicalLengthM,
    inventoryComplete: true,
    accessories: [
      if (accessoryQuantity > 0)
        AccessoryLength(
          type: AccessoryType.other,
          designation: 'Synthetic fitting',
          pipeSeries: series,
          nominalSize: size,
          quantity: accessoryQuantity,
          unitEquivalentLengthM: equivalentLengthM,
          source: 'Synthetic accessory test data',
        ),
    ],
  );
}

AutomaticSizingResult search({
  GasNetwork? network,
  Map<String, List<EquivalentLengthResult>>? candidates,
  bool includeRequirements = true,
  int maxEvaluations = 1000,
}) {
  final selectedNetwork = network ?? createNetwork();

  final consumptionNode = selectedNetwork.nodes.firstWhere(
    (node) => node.id == 'A',
  );

  final requirements = <String, List<AppliancePressureRequirement?>>{
    if (includeRequirements)
      'A': [
        AppliancePressureRequirement(
          appliance: consumptionNode.appliances.single,
          gasType: GasType.naturalGas,
          minimumPressurePa: 1800,
          maximumPressurePa: 2200,
          source: 'Synthetic appliance test data',
        ),
      ],
  };

  return AutomaticSizingCalculator.search(
    network: selectedNetwork,
    gas: GasPropertiesTable.get(GasReference.naturalGasRegionsVAndMetropolitan),
    supplyGaugePressurePa: 2000,
    elevationsByNodeM: {for (final node in selectedNetwork.nodes) node.id: 0.0},
    candidatesBySegment:
        candidates ??
        {
          for (final segment in selectedNetwork.segments)
            segment.id: [
              createCandidate(smallSize),
              createCandidate(largeSize),
            ],
        },
    requirementsByNode: requirements,
    maxEvaluations: maxEvaluations,
  );
}

void main() {
  group('AutomaticSizingCalculator', () {
    test('finds a candidate after rejecting the first', () {
      final result = search();

      expect(result.status, AutomaticSizingStatus.candidateFound);

      expect(result.hasCandidate, isTrue);
      expect(result.evaluatedConfigurations, 2);

      expect(result.selectedLengthsBySegment!['T1']!.nominalSize, largeSize);

      expect(
        result.evaluation!.status,
        NetworkConstraintStatus.withinCheckedLimits,
      );
    });

    test('respects the supplied candidate order', () {
      final result = search(
        network: createNetwork(powerKw: 1),
        candidates: {
          'T1': [createCandidate(largeSize), createCandidate(smallSize)],
        },
      );

      expect(result.hasCandidate, isTrue);
      expect(result.evaluatedConfigurations, 1);

      expect(result.selectedLengthsBySegment!['T1']!.nominalSize, largeSize);
    });

    test('enumerates combinations across two segments', () {
      final result = search(network: createNetwork(twoSegments: true));

      expect(result.hasCandidate, isTrue);
      expect(result.evaluatedConfigurations, 4);

      expect(result.selectedLengthsBySegment!['T1']!.nominalSize, largeSize);

      expect(result.selectedLengthsBySegment!['T2']!.nominalSize, largeSize);
    });

    test('reports an exhausted search without a candidate', () {
      final result = search(
        candidates: {
          'T1': [createCandidate(smallSize)],
        },
      );

      expect(result.status, AutomaticSizingStatus.noCandidateFound);

      expect(result.searchExhausted, isTrue);
      expect(result.hasCandidate, isFalse);
      expect(result.evaluatedConfigurations, 1);
      expect(result.selectedLengthsBySegment, isNull);
      expect(result.evaluation, isNull);
    });

    test('preserves incomplete constraint evaluations', () {
      final result = search(includeRequirements: false);

      expect(result.status, AutomaticSizingStatus.incompleteEvaluation);

      expect(result.incompleteConfigurations, 1);
      expect(result.evaluatedConfigurations, 2);
      expect(result.searchExhausted, isTrue);
      expect(result.hasCandidate, isFalse);
    });

    test('distinguishes the evaluation limit from exhaustion', () {
      final limited = search(maxEvaluations: 1);

      expect(limited.status, AutomaticSizingStatus.evaluationLimitReached);

      expect(limited.evaluatedConfigurations, 1);
      expect(limited.searchExhausted, isFalse);
      expect(limited.hasCandidate, isFalse);

      final exhausted = search(
        maxEvaluations: 1,
        candidates: {
          'T1': [createCandidate(smallSize)],
        },
      );

      expect(exhausted.status, AutomaticSizingStatus.noCandidateFound);

      final found = search(maxEvaluations: 2);

      expect(found.status, AutomaticSizingStatus.candidateFound);
    });

    test('rejects invalid evaluation limits', () {
      for (final limit in [-1, 0, 10001]) {
        expect(() => search(maxEvaluations: limit), throwsArgumentError);
      }
    });

    test('rejects missing and unknown segment candidates', () {
      expect(() => search(candidates: {}), throwsUnsupportedError);

      expect(() => search(candidates: {'T1': []}), throwsUnsupportedError);

      expect(
        () => search(
          candidates: {
            'T1': [createCandidate(smallSize)],
            'unknown': [createCandidate(largeSize)],
          },
        ),
        throwsArgumentError,
      );
    });

    test('rejects duplicate nominal sizes', () {
      expect(
        () => search(
          candidates: {
            'T1': [createCandidate(smallSize), createCandidate(smallSize)],
          },
        ),
        throwsArgumentError,
      );
    });

    test('requires consistent physical length and pipe series', () {
      expect(
        () => search(
          candidates: {
            'T1': [
              createCandidate(smallSize),
              createCandidate(largeSize, physicalLengthM: 20),
            ],
          },
        ),
        throwsArgumentError,
      );

      expect(
        () => search(
          candidates: {
            'T1': [
              createCandidate(smallSize),
              createCandidate(
                largeSize,
                series: ReferencePipeSeries.steelSchedule40,
              ),
            ],
          },
        ),
        throwsArgumentError,
      );
    });

    test('rejects inconsistent accessory quantities', () {
      expect(
        () => search(
          candidates: {
            'T1': [
              createCandidate(smallSize, accessoryQuantity: 2),
              createCandidate(largeSize, accessoryQuantity: 1),
            ],
          },
        ),
        throwsArgumentError,
      );
    });

    test('uses candidate-specific equivalent lengths', () {
      final result = search(
        candidates: {
          'T1': [
            createCandidate(
              smallSize,
              accessoryQuantity: 2,
              equivalentLengthM: 0.5,
            ),
            createCandidate(
              largeSize,
              accessoryQuantity: 2,
              equivalentLengthM: 1.5,
            ),
          ],
        },
      );

      expect(result.hasCandidate, isTrue);

      final selected = result.selectedLengthsBySegment!['T1']!;

      expect(selected.nominalSize, largeSize);
      expect(selected.physicalLengthM, 10);
      expect(selected.additionalLengthM, 3);
      expect(selected.calculationLengthM, 13);

      final pressure = result.evaluation!.pressureResult;

      expect(
        pressure.resultsBySegment['T1']!.partialLoss!.calculationLengthM,
        13,
      );
    });

    test('rejects unsupported pipe data before searching', () {
      expect(
        () => search(
          candidates: {
            'T1': [
              createCandidate(
                smallSize,
                series: ReferencePipeSeries.steelSchedule40,
              ),
              createCandidate(
                PipeNominalSize.inch6,
                series: ReferencePipeSeries.steelSchedule40,
              ),
            ],
          },
        ),
        throwsUnsupportedError,
      );
    });

    test('preserves immutable selected configurations', () {
      final candidates = {
        'T1': [createCandidate(smallSize), createCandidate(largeSize)],
      };

      final result = search(candidates: candidates);

      candidates['T1']!.clear();
      candidates.clear();

      expect(result.hasCandidate, isTrue);
      expect(result.selectedLengthsBySegment!.length, 1);

      expect(
        () => result.selectedLengthsBySegment!.clear(),
        throwsUnsupportedError,
      );
    });
  });
}
