import 'package:flutter_test/flutter_test.dart';

import 'package:cotizapro/engines/ds66/calculators/equivalent_length_calculator.dart';
import 'package:cotizapro/engines/ds66/calculators/network_pressure_calculator.dart';
import 'package:cotizapro/engines/ds66/models/accessory_length.dart';
import 'package:cotizapro/engines/ds66/models/gas_appliance.dart';
import 'package:cotizapro/engines/ds66/models/gas_network.dart';
import 'package:cotizapro/engines/ds66/tables/gas_properties_table.dart';
import 'package:cotizapro/engines/ds66/tables/pipe_reference_table.dart';

/// Synthetic fixtures for software verification only.
///
/// These inputs are not installation recommendations.
GasNetworkNode node(String id, [double? powerKw]) {
  return GasNetworkNode(
    id: id,
    appliances: [
      if (powerKw != null) GasAppliance(nominalPowerKw: powerKw, quantity: 1),
    ],
  );
}

GasNetworkSegment segment(String id, String from, String to) {
  return GasNetworkSegment(id: id, fromNodeId: from, toNodeId: to);
}

GasNetwork branchingNetwork() {
  return GasNetwork(
    supplyNodeId: 'R',
    nodes: [node('R'), node('A'), node('B', 10), node('C', 20), node('D', 5)],
    segments: [
      segment('T1', 'R', 'A'),
      segment('T2', 'A', 'B'),
      segment('T3', 'A', 'C'),
      segment('T4', 'C', 'D'),
    ],
  );
}

EquivalentLengthResult createLength({
  double physicalLengthM = 10,
  ReferencePipeSeries series = ReferencePipeSeries.copperTypeL,
  PipeNominalSize size = PipeNominalSize.inch1_2,
  Iterable<AccessoryLength> accessories = const [],
}) {
  return EquivalentLengthCalculator.calculate(
    pipeSeries: series,
    nominalSize: size,
    physicalLengthM: physicalLengthM,
    inventoryComplete: true,
    accessories: accessories,
  );
}

Map<String, EquivalentLengthResult> createLengths(GasNetwork network) {
  return {for (final segment in network.segments) segment.id: createLength()};
}

NetworkPressureResult calculate({
  GasNetwork? network,
  double supplyPressurePa = 2000,
  Map<String, EquivalentLengthResult>? lengths,
}) {
  final selectedNetwork = network ?? branchingNetwork();

  return NetworkPressureCalculator.calculateFullDemand(
    network: selectedNetwork,
    gas: GasPropertiesTable.get(GasReference.naturalGasRegionsVAndMetropolitan),
    supplyGaugePressurePa: supplyPressurePa,
    lengthsBySegment: lengths ?? createLengths(selectedNetwork),
  );
}

void main() {
  group('NetworkPressureCalculator', () {
    test('accumulates losses along each network path', () {
      final result = calculate();

      expect(result.topology.totalInstalledPowerKw, 35);

      // Independent arithmetic reference values.
      const t1 = 434.0147756176336;
      const t2 = 35.429777601439476;
      const t3 = 221.43611000899668;
      const t4 = 8.857444400359869;

      expect(
        result.resultsBySegment['T1']!.partialLoss!.pressureLossPa,
        closeTo(t1, 1e-8),
      );

      expect(result.cumulativeLossByNodePa['B'], closeTo(t1 + t2, 1e-8));

      expect(result.cumulativeLossByNodePa['C'], closeTo(t1 + t3, 1e-8));

      expect(result.cumulativeLossByNodePa['D'], closeTo(t1 + t3 + t4, 1e-8));

      expect(
        result.remainingPressureByNodePa['D'],
        closeTo(2000 - t1 - t3 - t4, 1e-8),
      );

      expect(result.hasUnavailablePressure, isFalse);

      for (final segment in result.resultsBySegment.values) {
        expect(segment.status, SegmentPressureStatus.calculated);
      }
    });

    test('uses equivalent rather than physical length', () {
      final network = branchingNetwork();
      final lengths = createLengths(network);

      lengths['T1'] = createLength(
        accessories: [
          AccessoryLength(
            type: AccessoryType.other,
            designation: 'Synthetic accessory',
            pipeSeries: ReferencePipeSeries.copperTypeL,
            nominalSize: PipeNominalSize.inch1_2,
            quantity: 2,
            unitEquivalentLengthM: 1,
            source: 'Synthetic test data',
          ),
        ],
      );

      final original = calculate(network: network);

      final adjusted = calculate(network: network, lengths: lengths);

      final segment = adjusted.resultsBySegment['T1']!;

      expect(segment.length.physicalLengthM, 10);
      expect(segment.length.additionalLengthM, 2);
      expect(segment.length.calculationLengthM, 12);

      final originalLoss =
          original.resultsBySegment['T1']!.partialLoss!.pressureLossPa;

      expect(
        segment.partialLoss!.pressureLossPa,
        closeTo(originalLoss * 1.2, 1e-8),
      );
    });

    test('preserves root pressure and segment metadata', () {
      final result = calculate();

      expect(result.supplyGaugePressurePa, 2000);
      expect(result.remainingPressureByNodePa['R'], 2000);
      expect(result.cumulativeLossByNodePa['R'], 0);

      final t3 = result.resultsBySegment['T3']!;

      expect(t3.segment.fromNodeId, 'A');
      expect(t3.segment.toNodeId, 'C');
      expect(t3.installedPowerKw, 25);
      expect(t3.partialLoss!.calculationPowerKw, 25);
      expect(t3.partialLoss!.demand.factor, 1);

      expect(
        t3.partialLoss!.inletGaugePressurePa,
        result.remainingPressureByNodePa['A'],
      );
    });

    test('stops exhausted branches independently', () {
      final network = GasNetwork(
        supplyNodeId: 'R',
        nodes: [node('R'), node('A', 10), node('B', 10), node('C', 5)],
        segments: [
          segment('T1', 'R', 'A'),
          segment('T2', 'A', 'B'),
          segment('T3', 'R', 'C'),
        ],
      );

      final result = calculate(network: network, supplyPressurePa: 100);

      final exhausted = result.resultsBySegment['T1']!;
      final blocked = result.resultsBySegment['T2']!;
      final independent = result.resultsBySegment['T3']!;

      expect(exhausted.status, SegmentPressureStatus.pressureExhausted);

      expect(exhausted.cumulativeLossPa, greaterThan(100));

      expect(exhausted.remainingGaugePressurePa, isNull);

      expect(blocked.status, SegmentPressureStatus.upstreamUnavailable);

      expect(blocked.partialLoss, isNull);
      expect(blocked.cumulativeLossPa, isNull);

      expect(result.remainingPressureByNodePa['B'], isNull);

      expect(independent.status, SegmentPressureStatus.calculated);

      expect(
        independent.remainingGaugePressurePa,
        closeTo(91.14255559964013, 1e-8),
      );

      expect(result.hasUnavailablePressure, isTrue);
    });

    test('rejects missing segment length data', () {
      final network = branchingNetwork();
      final lengths = createLengths(network);

      lengths.remove('T3');

      expect(
        () => calculate(network: network, lengths: lengths),
        throwsUnsupportedError,
      );
    });

    test('rejects length data for unknown segments', () {
      final network = branchingNetwork();
      final lengths = createLengths(network);

      lengths['unknown'] = createLength();

      expect(
        () => calculate(network: network, lengths: lengths),
        throwsArgumentError,
      );
    });

    test('rejects invalid supply pressure', () {
      for (final pressure in [
        0.0,
        -1.0,
        double.nan,
        double.infinity,
        double.negativeInfinity,
      ]) {
        expect(
          () => calculate(supplyPressurePa: pressure),
          throwsArgumentError,
        );
      }
    });

    test('rejects pressure outside the supported method', () {
      expect(() => calculate(supplyPressurePa: 10000), throwsUnsupportedError);
    });

    test('rejects networks without installed demand', () {
      final network = GasNetwork(
        supplyNodeId: 'R',
        nodes: [node('R'), node('A')],
        segments: [segment('T1', 'R', 'A')],
      );

      expect(() => calculate(network: network), throwsUnsupportedError);
    });

    test('rejects draft branches without downstream demand', () {
      final network = GasNetwork(
        supplyNodeId: 'R',
        nodes: [node('R'), node('A', 10), node('B')],
        segments: [segment('T1', 'R', 'A'), segment('T2', 'R', 'B')],
      );

      expect(() => calculate(network: network), throwsUnsupportedError);
    });

    test('rejects unsupported pipe reference data', () {
      final network = branchingNetwork();
      final lengths = createLengths(network);

      lengths['T1'] = createLength(
        series: ReferencePipeSeries.steelSchedule40,
        size: PipeNominalSize.inch6,
      );

      expect(
        () => calculate(network: network, lengths: lengths),
        throwsUnsupportedError,
      );
    });

    test('preserves immutable calculation results', () {
      final network = branchingNetwork();
      final lengths = createLengths(network);

      final result = calculate(network: network, lengths: lengths);

      lengths.clear();

      expect(result.resultsBySegment.length, 4);

      expect(() => result.resultsBySegment.clear(), throwsUnsupportedError);

      expect(
        () => result.cumulativeLossByNodePa.clear(),
        throwsUnsupportedError,
      );

      expect(
        () => result.remainingPressureByNodePa.clear(),
        throwsUnsupportedError,
      );
    });
  });
}
