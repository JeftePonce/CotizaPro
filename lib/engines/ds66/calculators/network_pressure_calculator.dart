import '../models/gas_network.dart';
import '../models/gas_properties.dart';
import '../models/pressure_loss_result.dart';
import 'equivalent_length_calculator.dart';
import 'network_topology_calculator.dart';
import 'pressure_loss_calculator.dart';
import 'simultaneity_calculator.dart';

/// Arithmetic calculation status.
///
/// A calculated result does not imply regulatory
/// compliance or sufficient appliance pressure.
enum SegmentPressureStatus {
  calculated,
  pressureExhausted,
  upstreamUnavailable,
}

/// Pressure calculation result for one network segment.
final class SegmentPressureResult {
  final GasNetworkSegment segment;
  final EquivalentLengthResult length;
  final double installedPowerKw;

  final PressureLossResult? partialLoss;
  final double? cumulativeLossPa;
  final double? remainingGaugePressurePa;

  final SegmentPressureStatus status;

  const SegmentPressureResult._({
    required this.segment,
    required this.length,
    required this.installedPowerKw,
    required this.partialLoss,
    required this.cumulativeLossPa,
    required this.remainingGaugePressurePa,
    required this.status,
  });
}

/// Experimental pressure results for a rooted network.
///
/// Only friction losses are considered.
/// Elevation effects and regulatory pressure limits
/// are not evaluated here.
final class NetworkPressureResult {
  final NetworkTopologyResult topology;
  final GasProperties gas;
  final double supplyGaugePressurePa;

  final Map<String, SegmentPressureResult> resultsBySegment;

  final Map<String, double?> cumulativeLossByNodePa;
  final Map<String, double?> remainingPressureByNodePa;

  NetworkPressureResult._({
    required this.topology,
    required this.gas,
    required this.supplyGaugePressurePa,
    required Map<String, SegmentPressureResult> resultsBySegment,
    required Map<String, double?> cumulativeLossByNodePa,
    required Map<String, double?> remainingPressureByNodePa,
  }) : resultsBySegment = Map<String, SegmentPressureResult>.unmodifiable(
         resultsBySegment,
       ),
       cumulativeLossByNodePa = Map<String, double?>.unmodifiable(
         cumulativeLossByNodePa,
       ),
       remainingPressureByNodePa = Map<String, double?>.unmodifiable(
         remainingPressureByNodePa,
       );

  /// Indicates whether any segment exhausted its
  /// available pressure or could not be evaluated.
  bool get hasUnavailablePressure => resultsBySegment.values.any(
    (result) => result.status != SegmentPressureStatus.calculated,
  );
}

/// Integrates topology, demand, equivalent length
/// and partial pressure loss calculations.
///
/// Initial experimental scope:
/// - One supply and rooted directed trees.
/// - Full installed demand without reduction.
/// - Supported pipe reference series.
/// - Positive consumption downstream of every segment.
/// - No elevation corrections.
/// - No regulators or pressure changes along the network.
///
/// This calculator is not a regulatory compliance check.
abstract final class NetworkPressureCalculator {
  static NetworkPressureResult calculateFullDemand({
    required GasNetwork network,
    required GasProperties gas,
    required double supplyGaugePressurePa,
    required Map<String, EquivalentLengthResult> lengthsBySegment,
  }) {
    _validateSupplyPressure(supplyGaugePressurePa);

    final topology = NetworkTopologyCalculator.analyze(network);

    if (topology.totalInstalledPowerKw <= 0) {
      throw UnsupportedError('The network has no installed demand.');
    }

    final lengths = Map<String, EquivalentLengthResult>.unmodifiable(
      lengthsBySegment,
    );

    final segmentIds = network.segments.map((segment) => segment.id).toSet();

    for (final id in lengths.keys) {
      if (!segmentIds.contains(id)) {
        throw ArgumentError('Length data references unknown segment $id.');
      }
    }

    final incomingByNode = <String, GasNetworkSegment>{};

    for (final segment in network.segments) {
      if (!lengths.containsKey(segment.id)) {
        throw UnsupportedError(
          'Length data is missing for segment '
          '${segment.id}.',
        );
      }

      final power = topology.installedPowerBySegmentKw[segment.id]!;

      if (power <= 0) {
        throw UnsupportedError(
          'Segment ${segment.id} has no downstream '
          'installed demand.',
        );
      }

      incomingByNode[segment.toNodeId] = segment;
    }

    final results = <String, SegmentPressureResult>{};

    final cumulativeLosses = <String, double?>{network.supplyNodeId: 0.0};

    final remainingPressures = <String, double?>{
      network.supplyNodeId: supplyGaugePressurePa,
    };

    // Parents are visited before their descendants.
    for (final nodeId in topology.traversalOrder.skip(1)) {
      final segment = incomingByNode[nodeId]!;

      final length = lengths[segment.id]!;

      final power = topology.installedPowerBySegmentKw[segment.id]!;

      final inletPressure = remainingPressures[segment.fromNodeId];

      if (inletPressure == null) {
        cumulativeLosses[nodeId] = null;
        remainingPressures[nodeId] = null;

        results[segment.id] = SegmentPressureResult._(
          segment: segment,
          length: length,
          installedPowerKw: power,
          partialLoss: null,
          cumulativeLossPa: null,
          remainingGaugePressurePa: null,
          status: SegmentPressureStatus.upstreamUnavailable,
        );

        continue;
      }

      final demand = SimultaneityCalculator.fullDemand(installedPowerKw: power);

      final partialLoss = PressureLossCalculator.calculate(
        gas: gas,
        demand: demand,
        pipeSeries: length.pipeSeries,
        nominalSize: length.nominalSize,
        calculationLengthM: length.calculationLengthM,
        inletGaugePressurePa: inletPressure,
      );

      final parentLoss = cumulativeLosses[segment.fromNodeId]!;

      final cumulativeLoss = parentLoss + partialLoss.pressureLossPa;

      if (!cumulativeLoss.isFinite) {
        throw StateError(
          'Accumulated pressure loss is not finite '
          'at segment ${segment.id}.',
        );
      }

      final remainingPressure = supplyGaugePressurePa - cumulativeLoss;

      final pressureExhausted = remainingPressure <= 0;

      final double? availablePressure = pressureExhausted
          ? null
          : remainingPressure;

      cumulativeLosses[nodeId] = cumulativeLoss;
      remainingPressures[nodeId] = availablePressure;

      results[segment.id] = SegmentPressureResult._(
        segment: segment,
        length: length,
        installedPowerKw: power,
        partialLoss: partialLoss,
        cumulativeLossPa: cumulativeLoss,
        remainingGaugePressurePa: availablePressure,
        status: pressureExhausted
            ? SegmentPressureStatus.pressureExhausted
            : SegmentPressureStatus.calculated,
      );
    }

    return NetworkPressureResult._(
      topology: topology,
      gas: gas,
      supplyGaugePressurePa: supplyGaugePressurePa,
      resultsBySegment: results,
      cumulativeLossByNodePa: cumulativeLosses,
      remainingPressureByNodePa: remainingPressures,
    );
  }

  static void _validateSupplyPressure(double pressurePa) {
    if (!pressurePa.isFinite || pressurePa <= 0) {
      throw ArgumentError.value(
        pressurePa,
        'supplyGaugePressurePa',
        'Supply pressure must be finite and positive.',
      );
    }

    if (pressurePa >= PressureLossCalculator.upperPressureLimitPa) {
      throw UnsupportedError(
        'Supply pressure is outside the supported '
        'pressure loss method.',
      );
    }
  }
}
