import 'package:flutter_test/flutter_test.dart';

import 'package:cotizapro/engines/ds66/calculators/automatic_sizing_calculator.dart';
import 'package:cotizapro/engines/ds66/calculators/network_constraint_evaluator.dart';
import 'package:cotizapro/engines/ds66/calculators/sizing_candidate_generator.dart';
import 'package:cotizapro/engines/ds66/models/accessory_length.dart';
import 'package:cotizapro/engines/ds66/models/gas_appliance.dart';
import 'package:cotizapro/engines/ds66/models/gas_network.dart';
import 'package:cotizapro/engines/ds66/models/gas_properties.dart';
import 'package:cotizapro/engines/ds66/models/sizing_accessory.dart';
import 'package:cotizapro/engines/ds66/tables/gas_properties_table.dart';
import 'package:cotizapro/engines/ds66/tables/pipe_reference_table.dart';

const copper = ReferencePipeSeries.copperTypeL;
const steel = ReferencePipeSeries.steelSchedule40;

const smallSize = PipeNominalSize.inch1_2;
const largeSize = PipeNominalSize.inch3_4;

AccessoryEquivalentReference reference(
  double lengthM, {
  String source = 'Synthetic test data',
}) {
  return AccessoryEquivalentReference(
    unitEquivalentLengthM: lengthM,
    source: source,
  );
}

/// Synthetic accessory for software verification only.
SizingAccessory createAccessory({
  ReferencePipeSeries series = copper,
  int quantity = 2,
  String designation = 'Synthetic accessory',
  Map<PipeNominalSize, AccessoryEquivalentReference>? references,
}) {
  return SizingAccessory(
    type: AccessoryType.other,
    designation: designation,
    pipeSeries: series,
    quantity: quantity,
    referencesBySize:
        references ?? {smallSize: reference(0.5), largeSize: reference(1.5)},
  );
}

SizingCandidateSet generate({
  ReferencePipeSeries series = copper,
  double physicalLengthM = 10,
  bool inventoryComplete = true,
  Iterable<SizingAccessory> accessories = const [],
  Iterable<PipeNominalSize>? sizes,
}) {
  return SizingCandidateGenerator.generate(
    pipeSeries: series,
    physicalLengthM: physicalLengthM,
    inventoryComplete: inventoryComplete,
    accessories: accessories,
    allowedSizes: sizes,
  );
}

void main() {
  group('SizingCandidateGenerator', () {
    test('generates documented copper candidates', () {
      final result = generate();

      expect(result.hasCandidates, isTrue);
      expect(result.hasExcludedCandidates, isTrue);
      expect(result.candidates.length, 9);
      expect(result.consideredSizeCount, 11);

      expect(result.candidates.first.nominalSize, PipeNominalSize.inch3_8);

      expect(
        result.exclusionsBySize[PipeNominalSize.inch2_1_2]!.reasons,
        contains(CandidateExclusionReason.missingInternalDiameter),
      );

      for (final candidate in result.candidates) {
        expect(candidate.physicalLengthM, 10);
        expect(candidate.calculationLengthM, 10);
        expect(candidate.accessories, isEmpty);
      }
    });

    test('excludes incomplete steel references', () {
      final result = generate(series: steel);

      expect(result.candidates.length, 8);
      expect(result.exclusionsBySize.length, 3);
      expect(result.consideredSizeCount, 11);

      final sixInch = result.exclusionsBySize[PipeNominalSize.inch6]!;

      expect(
        sixInch.reasons,
        unorderedEquals([
          CandidateExclusionReason.missingFrictionFactor,
          CandidateExclusionReason.missingSteelDiameterPower5,
        ]),
      );

      expect(
        result.exclusionsBySize[PipeNominalSize.inch2_1_2]!.reasons,
        contains(CandidateExclusionReason.missingInternalDiameter),
      );
    });

    test('filters and sorts explicitly allowed sizes', () {
      final result = generate(sizes: [largeSize, smallSize]);

      expect(
        result.candidates.map((candidate) => candidate.nominalSize).toList(),
        [smallSize, largeSize],
      );

      expect(result.exclusionsBySize, isEmpty);
      expect(result.hasExcludedCandidates, isFalse);
      expect(result.consideredSizeCount, 2);
    });

    test('uses size-specific accessory references', () {
      final result = generate(
        accessories: [createAccessory()],
        sizes: [smallSize, largeSize],
      );

      final small = result.candidates.first;
      final large = result.candidates.last;

      expect(small.physicalLengthM, 10);
      expect(large.physicalLengthM, 10);

      expect(small.additionalLengthM, 1);
      expect(large.additionalLengthM, 3);

      expect(small.calculationLengthM, 11);
      expect(large.calculationLengthM, 13);

      expect(small.accessories.single.quantity, 2);
      expect(large.accessories.single.quantity, 2);

      expect(large.accessories.single.source, 'Synthetic test data');
    });

    test('preserves missing accessory diagnostics', () {
      final result = generate(
        accessories: [
          createAccessory(references: {smallSize: reference(0.5)}),
        ],
        sizes: [smallSize, largeSize],
      );

      expect(result.candidates.length, 1);

      expect(result.candidates.single.nominalSize, smallSize);

      final excluded = result.exclusionsBySize[largeSize]!;

      expect(excluded.reasons, [
        CandidateExclusionReason.missingAccessoryReference,
      ]);

      expect(excluded.missingAccessoryDesignations, ['Synthetic accessory']);
    });

    test('returns diagnostics when no candidate exists', () {
      final result = generate(
        accessories: [createAccessory(references: {})],
        sizes: [smallSize, largeSize],
      );

      expect(result.hasCandidates, isFalse);
      expect(result.candidates, isEmpty);
      expect(result.exclusionsBySize.length, 2);

      for (final exclusion in result.exclusionsBySize.values) {
        expect(
          exclusion.reasons,
          contains(CandidateExclusionReason.missingAccessoryReference),
        );
      }
    });

    test('rejects an incomplete accessory inventory', () {
      expect(() => generate(inventoryComplete: false), throwsUnsupportedError);
    });

    test('rejects mismatched accessory pipe series', () {
      expect(
        () => generate(accessories: [createAccessory(series: steel)]),
        throwsArgumentError,
      );
    });

    test('rejects invalid physical lengths', () {
      for (final value in [
        -1.0,
        0.0,
        double.nan,
        double.infinity,
        double.negativeInfinity,
      ]) {
        expect(() => generate(physicalLengthM: value), throwsArgumentError);
      }
    });

    test('rejects empty or duplicate allowed sizes', () {
      expect(() => generate(sizes: []), throwsArgumentError);

      expect(
        () => generate(sizes: [smallSize, smallSize]),
        throwsArgumentError,
      );
    });

    test('validates accessory input and source data', () {
      for (final value in [0.0, -1.0, double.nan, double.infinity]) {
        expect(() => reference(value), throwsArgumentError);
      }

      expect(() => reference(1, source: ' '), throwsArgumentError);

      expect(() => createAccessory(quantity: 0), throwsArgumentError);

      expect(() => createAccessory(designation: ''), throwsArgumentError);
    });

    test('preserves immutable references and results', () {
      final references = {smallSize: reference(0.5)};

      final accessory = createAccessory(references: references);

      references.clear();

      expect(accessory.referencesBySize.length, 1);

      final result = generate(
        accessories: [accessory],
        sizes: [smallSize, largeSize],
      );

      expect(result.candidates.length, 1);

      expect(() => accessory.referencesBySize.clear(), throwsUnsupportedError);

      expect(() => result.candidates.clear(), throwsUnsupportedError);

      expect(() => result.exclusionsBySize.clear(), throwsUnsupportedError);

      final excluded = result.exclusionsBySize[largeSize]!;

      expect(() => excluded.reasons.clear(), throwsUnsupportedError);

      expect(
        () => excluded.missingAccessoryDesignations.clear(),
        throwsUnsupportedError,
      );
    });

    test('integrates generated candidates with sizing search', () {
      final appliance = GasAppliance(nominalPowerKw: 20, quantity: 1);

      final network = GasNetwork(
        supplyNodeId: 'R',
        nodes: [
          GasNetworkNode(id: 'R'),
          GasNetworkNode(id: 'A', appliances: [appliance]),
        ],
        segments: [GasNetworkSegment(id: 'T1', fromNodeId: 'R', toNodeId: 'A')],
      );

      final generated = generate(
        accessories: [createAccessory()],
        sizes: [smallSize, largeSize],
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

      expect(selected.nominalSize, largeSize);
      expect(selected.calculationLengthM, 13);

      expect(
        result.evaluation!.status,
        NetworkConstraintStatus.withinCheckedLimits,
      );
    });
  });
}
