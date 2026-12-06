import 'package:flutter_test/flutter_test.dart';

import 'package:cotizapro/engines/ds66/calculators/equivalent_length_calculator.dart';
import 'package:cotizapro/engines/ds66/calculators/network_pressure_calculator.dart';
import 'package:cotizapro/engines/ds66/models/gas_appliance.dart';
import 'package:cotizapro/engines/ds66/models/gas_network.dart';
import 'package:cotizapro/engines/ds66/tables/gas_properties_table.dart';
import 'package:cotizapro/engines/ds66/tables/pipe_reference_table.dart';

/// Synthetic fixtures for software verification only.
///
/// These inputs are not installation recommendations.
GasNetwork createNetwork({double powerKw = 1}) {
  return GasNetwork(
    supplyNodeId: 'R',
    nodes: [
      GasNetworkNode(id: 'R'),
      GasNetworkNode(id: 'A'),
      GasNetworkNode(
        id: 'B',
        appliances: [GasAppliance(nominalPowerKw: powerKw, quantity: 1)],
      ),
      GasNetworkNode(
        id: 'C',
        appliances: [GasAppliance(nominalPowerKw: powerKw, quantity: 1)],
      ),
    ],
    segments: [
      GasNetworkSegment(id: 'T1', fromNodeId: 'R', toNodeId: 'A'),
      GasNetworkSegment(id: 'T2', fromNodeId: 'A', toNodeId: 'B'),
      GasNetworkSegment(id: 'T3', fromNodeId: 'R', toNodeId: 'C'),
    ],
  );
}

EquivalentLengthResult createLength({
  double physicalLengthM = 40,
  ReferencePipeSeries series = ReferencePipeSeries.copperTypeL,
  PipeNominalSize size = PipeNominalSize.inch1_2,
}) {
  return EquivalentLengthCalculator.calculate(
    pipeSeries: series,
    nominalSize: size,
    physicalLengthM: physicalLengthM,
    inventoryComplete: true,
    accessories: const [],
  );
}

Map<String, EquivalentLengthResult> createLengths({
  double physicalLengthM = 40,
}) {
  return {
    for (final id in ['T1', 'T2', 'T3'])
      id: createLength(physicalLengthM: physicalLengthM),
  };
}

const defaultElevations = <String, double>{'R': 0, 'A': 15, 'B': 20, 'C': 0};

const naturalGas = GasReference.naturalGasRegionsVAndMetropolitan;

NetworkPressureResult calculate({
  GasNetwork? network,
  GasReference reference = naturalGas,
  double supplyPressurePa = 2000,
  Map<String, double> elevations = defaultElevations,
  Map<String, EquivalentLengthResult>? lengths,
}) {
  return NetworkPressureCalculator.calculateFullDemandWithElevations(
    network: network ?? createNetwork(),
    gas: GasPropertiesTable.get(reference),
    supplyGaugePressurePa: supplyPressurePa,
    lengthsBySegment: lengths ?? createLengths(),
    elevationsByNodeM: elevations,
  );
}

void main() {
  group('Network elevation integration', () {
    test('preserves legacy results at equal elevations', () {
      final network = createNetwork();
      final lengths = createLengths();

      final legacy = NetworkPressureCalculator.calculateFullDemand(
        network: network,
        gas: GasPropertiesTable.get(naturalGas),
        supplyGaugePressurePa: 2000,
        lengthsBySegment: lengths,
      );

      final explicit = calculate(
        network: network,
        lengths: lengths,
        elevations: const {'R': 0, 'A': 0, 'B': 0, 'C': 0},
      );

      expect(
        explicit.remainingPressureByNodePa,
        legacy.remainingPressureByNodePa,
      );

      expect(explicit.cumulativeLossByNodePa, legacy.cumulativeLossByNodePa);

      expect(legacy.hasExplicitElevations, isFalse);
      expect(explicit.hasExplicitElevations, isTrue);
    });

    test('integrates natural gas elevation corrections', () {
      final result = calculate();

      final a = result.resultsBySegment['T1']!;
      final b = result.resultsBySegment['T2']!;

      expect(a.heightDifferenceM, 15);
      expect(b.heightDifferenceM, 5);

      expect(a.availability!.heightPressureChangePa, closeTo(73.8, 1e-9));

      expect(b.availability!.heightPressureChangePa, closeTo(98.4, 1e-9));

      final frictionB = result.cumulativeLossByNodePa['B']!;

      expect(
        result.remainingPressureByNodePa['B'],
        closeTo(2000 - frictionB + 98.4, 1e-9),
      );

      expect(
        b.partialLoss!.inletGaugePressurePa,
        result.remainingPressureByNodePa['A'],
      );
    });

    test('integrates LPG elevation corrections', () {
      final result = calculate(reference: GasReference.lpg);

      final b = result.resultsBySegment['T2']!;

      expect(b.availability!.heightPressureChangePa, closeTo(-240, 1e-9));

      expect(
        result.remainingPressureByNodePa['B'],
        closeTo(2000 - result.cumulativeLossByNodePa['B']! - 240, 1e-9),
      );
    });

    test('supports negative elevation differences', () {
      final result = calculate(
        elevations: const {'R': 0, 'A': -15, 'B': -20, 'C': 0},
      );

      expect(
        result.resultsBySegment['T2']!.availability!.heightPressureChangePa,
        closeTo(-98.4, 1e-9),
      );

      expect(
        result.remainingPressureByNodePa['B'],
        closeTo(2000 - result.cumulativeLossByNodePa['B']! - 98.4, 1e-9),
      );
    });

    test('is independent of the chosen reference level', () {
      final original = calculate();

      final shifted = calculate(
        elevations: const {'R': 100, 'A': 115, 'B': 120, 'C': 100},
      );

      expect(
        shifted.remainingPressureByNodePa,
        original.remainingPressureByNodePa,
      );

      expect(shifted.cumulativeLossByNodePa, original.cumulativeLossByNodePa);
    });

    test('combines friction and height before blocking a node', () {
      final result = calculate(
        network: createNetwork(powerKw: 5),
        supplyPressurePa: 10,
        lengths: createLengths(physicalLengthM: 20),
      );

      final a = result.resultsBySegment['T1']!;

      // Friction-only arithmetic would exhaust the
      // pressure, but the elevation contribution changes
      // the combined endpoint result.
      expect(a.partialLoss!.exhaustsInletPressure, isTrue);

      expect(a.status, SegmentPressureStatus.calculated);

      expect(a.remainingGaugePressurePa, greaterThan(0));

      expect(result.resultsBySegment['T2']!.partialLoss, isNotNull);
    });

    test('blocks an exhausted branch after height correction', () {
      final result = calculate(
        reference: GasReference.lpg,
        supplyPressurePa: 100,
      );

      expect(
        result.resultsBySegment['T1']!.status,
        SegmentPressureStatus.pressureExhausted,
      );

      expect(result.remainingPressureByNodePa['A'], isNull);

      expect(
        result.resultsBySegment['T2']!.status,
        SegmentPressureStatus.upstreamUnavailable,
      );

      expect(result.resultsBySegment['T2']!.availability, isNull);

      expect(
        result.resultsBySegment['T3']!.status,
        SegmentPressureStatus.calculated,
      );

      expect(result.hasUnavailablePressure, isTrue);
    });

    test('blocks pressure outside the supported range', () {
      final result = calculate(
        supplyPressurePa: 9900,
        elevations: const {'R': 0, 'A': 30, 'B': 35, 'C': 0},
      );

      expect(
        result.resultsBySegment['T1']!.status,
        SegmentPressureStatus.outsidePressureRange,
      );

      expect(result.remainingPressureByNodePa['A'], isNull);

      expect(
        result.resultsBySegment['T2']!.status,
        SegmentPressureStatus.upstreamUnavailable,
      );

      expect(
        result.resultsBySegment['T3']!.status,
        SegmentPressureStatus.calculated,
      );
    });

    test('rejects missing or unknown node elevations', () {
      final missing = Map<String, double>.of(defaultElevations);

      missing.remove('A');

      expect(() => calculate(elevations: missing), throwsUnsupportedError);

      final unknown = Map<String, double>.of(defaultElevations);

      unknown['unknown'] = 0;

      expect(() => calculate(elevations: unknown), throwsArgumentError);
    });

    test('rejects non-finite elevations', () {
      for (final value in [
        double.nan,
        double.infinity,
        double.negativeInfinity,
      ]) {
        final elevations = Map<String, double>.of(defaultElevations);

        elevations['A'] = value;

        expect(() => calculate(elevations: elevations), throwsArgumentError);
      }
    });

    test('rejects geometrically impossible elevation changes', () {
      final lengths = createLengths(physicalLengthM: 5);

      expect(() => calculate(lengths: lengths), throwsArgumentError);
    });

    test('preserves immutable elevation metadata', () {
      final elevations = Map<String, double>.of(defaultElevations);

      final result = calculate(elevations: elevations);

      elevations.clear();

      expect(result.elevationsByNodeM['A'], 15);
      expect(result.elevationsByNodeM.length, 4);

      expect(() => result.elevationsByNodeM.clear(), throwsUnsupportedError);
    });

    test('validates pipe references even in blocked branches', () {
      final lengths = createLengths();

      lengths['T2'] = createLength(
        series: ReferencePipeSeries.steelSchedule40,
        size: PipeNominalSize.inch6,
      );

      expect(
        () => calculate(
          reference: GasReference.lpg,
          supplyPressurePa: 100,
          lengths: lengths,
        ),
        throwsUnsupportedError,
      );
    });
  });
}
