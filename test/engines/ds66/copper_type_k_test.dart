import 'package:flutter_test/flutter_test.dart';

import 'package:cotizapro/engines/ds66/calculators/automatic_sizing_calculator.dart';
import 'package:cotizapro/engines/ds66/calculators/network_constraint_evaluator.dart';
import 'package:cotizapro/engines/ds66/calculators/pressure_loss_calculator.dart';
import 'package:cotizapro/engines/ds66/calculators/simultaneity_calculator.dart';
import 'package:cotizapro/engines/ds66/calculators/sizing_candidate_generator.dart';
import 'package:cotizapro/engines/ds66/models/gas_appliance.dart';
import 'package:cotizapro/engines/ds66/models/gas_network.dart';
import 'package:cotizapro/engines/ds66/models/gas_properties.dart';
import 'package:cotizapro/engines/ds66/models/pipe_specification.dart';
import 'package:cotizapro/engines/ds66/tables/complementary_pipe_catalog.dart';
import 'package:cotizapro/engines/ds66/tables/gas_properties_table.dart';
import 'package:cotizapro/engines/ds66/tables/pipe_reference_table.dart';

const copperK = ReferencePipeSeries.copperTypeK;
const copperL = ReferencePipeSeries.copperTypeL;

void main() {
  group('Experimental copper Type K integration', () {
    test('resolves documented copper K dimensions', () {
      const expected = {
        PipeNominalSize.inch1_2: 13.385,
        PipeNominalSize.inch3_4: 18.923,
        PipeNominalSize.inch1: 25.273,
        PipeNominalSize.inch1_1_2: 37.617,
      };

      for (final entry in expected.entries) {
        final diameter = PipeReferenceTable.internalDiameterMm(
          series: copperK,
          size: entry.key,
        );

        expect(diameter, closeTo(entry.value, 1e-9));
      }
    });

    test('preserves manufacturer geometry and source', () {
      final pipe = PipeReferenceTable.getPipe(
        series: copperK,
        size: PipeNominalSize.inch1_2,
      )!;

      final reference = ComplementaryPipeCatalog.findById('conmetal-k-012')!;

      expect(pipe.material, PipeMaterial.copper);
      expect(pipe.series, 'Type K');
      expect(pipe.nominalDesignation, '1/2"');
      expect(pipe.externalDiameterMm, 15.875);
      expect(pipe.wallThicknessMm, 1.245);
      expect(pipe.isDiameterCalculated, isTrue);
      expect(pipe.source, reference.source);
    });

    test('does not infer undocumented copper K sizes', () {
      expect(
        PipeReferenceTable.getPipe(
          series: copperK,
          size: PipeNominalSize.inch2,
        ),
        isNull,
      );

      expect(PipeReferenceTable.availableSizes(copperK), [
        PipeNominalSize.inch1_2,
        PipeNominalSize.inch3_4,
        PipeNominalSize.inch1,
        PipeNominalSize.inch1_1_2,
      ]);
    });

    test('preserves existing copper L geometry', () {
      expect(
        PipeReferenceTable.internalDiameterMm(
          series: copperL,
          size: PipeNominalSize.inch1_2,
        ),
        13.84,
      );

      expect(PipeReferenceTable.availableSizes(copperL).length, 9);
    });

    test('calculates experimental copper K pressure loss', () {
      final result = PressureLossCalculator.calculate(
        gas: GasPropertiesTable.get(
          GasReference.naturalGasRegionsVAndMetropolitan,
        ),
        demand: SimultaneityCalculator.fullDemand(installedPowerKw: 20),
        pipeSeries: copperK,
        nominalSize: PipeNominalSize.inch1_2,
        calculationLengthM: 10,
        inletGaugePressurePa: 2000,
      );

      expect(result.pressureLossPa, closeTo(167.50084046231476, 1e-8));

      expect(result.frictionFactorK, 1800);
      expect(result.pipe.series, 'Type K');

      expect(result.diameterPower5Source, contains(result.pipe.source));
    });

    test('rejects copper K sizes without dimensions', () {
      expect(
        () => PressureLossCalculator.calculate(
          gas: GasPropertiesTable.get(
            GasReference.naturalGasRegionsVAndMetropolitan,
          ),
          demand: SimultaneityCalculator.fullDemand(installedPowerKw: 20),
          pipeSeries: copperK,
          nominalSize: PipeNominalSize.inch2,
          calculationLengthM: 10,
          inletGaugePressurePa: 2000,
        ),
        throwsUnsupportedError,
      );
    });

    test('generates documented copper K candidates', () {
      final generated = SizingCandidateGenerator.generate(
        pipeSeries: copperK,
        physicalLengthM: 10,
        inventoryComplete: true,
        accessories: const [],
      );

      expect(generated.candidates.length, 4);
      expect(generated.exclusionsBySize.length, 7);
      expect(generated.consideredSizeCount, 11);

      expect(generated.candidates.first.nominalSize, PipeNominalSize.inch1_2);

      for (final candidate in generated.candidates) {
        expect(candidate.pipeSeries, copperK);
      }
    });

    test('integrates copper K with automatic sizing', () {
      // Synthetic network and pressure requirements.
      // This test is not an installation recommendation.
      final appliance = GasAppliance(nominalPowerKw: 20, quantity: 1);

      final network = GasNetwork(
        supplyNodeId: 'R',
        nodes: [
          GasNetworkNode(id: 'R'),
          GasNetworkNode(id: 'A', appliances: [appliance]),
        ],
        segments: [GasNetworkSegment(id: 'T1', fromNodeId: 'R', toNodeId: 'A')],
      );

      final generated = SizingCandidateGenerator.generate(
        pipeSeries: copperK,
        physicalLengthM: 10,
        inventoryComplete: true,
        accessories: const [],
        allowedSizes: const [PipeNominalSize.inch1_2, PipeNominalSize.inch3_4],
      );

      final result = AutomaticSizingCalculator.search(
        network: network,
        gas: GasPropertiesTable.get(
          GasReference.naturalGasRegionsVAndMetropolitan,
        ),
        supplyGaugePressurePa: 2000,
        elevationsByNodeM: const {'R': 0, 'A': 0},
        candidatesBySegment: {'T1': generated.candidates},
        requirementsByNode: {
          'A': [
            AppliancePressureRequirement(
              appliance: appliance,
              gasType: GasType.naturalGas,
              minimumPressurePa: 1800,
              maximumPressurePa: 2200,
              source: 'Synthetic appliance test data',
            ),
          ],
        },
      );

      expect(result.hasCandidate, isTrue);
      expect(result.evaluatedConfigurations, 2);

      final selected = result.selectedLengthsBySegment!['T1']!;

      expect(selected.pipeSeries, copperK);

      expect(selected.nominalSize, PipeNominalSize.inch3_4);

      expect(
        result.evaluation!.status,
        NetworkConstraintStatus.withinCheckedLimits,
      );
    });
  });
}
