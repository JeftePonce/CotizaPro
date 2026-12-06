import '../models/gas_network.dart';
import '../models/gas_properties.dart';
import '../models/pressure_loss_result.dart';
import '../tables/pipe_reference_table.dart';
import 'equivalent_length_calculator.dart';
import 'network_topology_calculator.dart';
import 'pressure_availability_calculator.dart';
import 'pressure_loss_calculator.dart';
import 'simultaneity_calculator.dart';

/// Arithmetic status, not a regulatory approval.
enum SegmentPressureStatus {
  calculated,
  pressureExhausted,
  upstreamUnavailable,
  outsidePressureRange,
}

/// Experimental pressure calculation for one segment.
final class SegmentPressureResult {
  final GasNetworkSegment segment;
  final EquivalentLengthResult length;
  final double installedPowerKw;

  final double heightDifferenceM;

  final PressureLossResult? partialLoss;
  final PressureAvailabilityResult? availability;

  /// Cumulative friction loss only.
  final double? cumulativeLossPa;

  /// Estimated pressure including elevation effects.
  final double? remainingGaugePressurePa;

  final SegmentPressureStatus status;

  const SegmentPressureResult._({
    required this.segment,
    required this.length,
    required this.installedPowerKw,
    required this.heightDifferenceM,
    required this.partialLoss,
    required this.availability,
    required this.cumulativeLossPa,
    required this.remainingGaugePressurePa,
    required this.status,
  });
}

/// Experimental pressure results for a rooted network.
///
/// These results do not establish regulatory compliance.
final class NetworkPressureResult {
  final NetworkTopologyResult topology;
  final GasProperties gas;
  final double supplyGaugePressurePa;

  final bool hasExplicitElevations;
  final Map<String, double> elevationsByNodeM;

  final Map<String, SegmentPressureResult> resultsBySegment;

  /// Cumulative friction losses, without elevation correction.
  final Map<String, double?> cumulativeLossByNodePa;

  /// Estimated pressures, including elevation correction.
  final Map<String, double?> remainingPressureByNodePa;

  NetworkPressureResult._({
    required this.topology,
    required this.gas,
    required this.supplyGaugePressurePa,
    required this.hasExplicitElevations,
    required Map<String, double> elevationsByNodeM,
    required Map<String, SegmentPressureResult> resultsBySegment,
    required Map<String, double?> cumulativeLossByNodePa,
    required Map<String, double?> remainingPressureByNodePa,
  }) : elevationsByNodeM = Map<String, double>.unmodifiable(elevationsByNodeM),
       resultsBySegment = Map<String, SegmentPressureResult>.unmodifiable(
         resultsBySegment,
       ),
       cumulativeLossByNodePa = Map<String, double?>.unmodifiable(
         cumulativeLossByNodePa,
       ),
       remainingPressureByNodePa = Map<String, double?>.unmodifiable(
         remainingPressureByNodePa,
       );

  bool get hasUnavailablePressure => resultsBySegment.values.any(
    (result) => result.status != SegmentPressureStatus.calculated,
  );
}

/// Experimental network pressure calculator.
///
/// Supported scope:
/// - Single-supply rooted directed trees.
/// - Full installed demand.
/// - Supported pipe reference series.
/// - No intermediate regulators.
/// - Elevations evaluated at modeled nodes.
///
/// A calculated result is not an installation approval.
abstract final class NetworkPressureCalculator {
  /// Legacy calculation without elevation corrections.
  ///
  /// Zero elevations are assumed, not documented.
  static NetworkPressureResult calculateFullDemand({
    required GasNetwork network,
    required GasProperties gas,
    required double supplyGaugePressurePa,
    required Map<String, EquivalentLengthResult> lengthsBySegment,
  }) {
    return _calculate(
      network: network,
      gas: gas,
      supplyGaugePressurePa: supplyGaugePressurePa,
      lengthsBySegment: lengthsBySegment,
      elevationsByNodeM: null,
    );
  }

  /// Calculates network pressure with explicit elevations.
  ///
  /// Every node must have an elevation expressed in meters
  /// relative to the same reference level.
  static NetworkPressureResult calculateFullDemandWithElevations({
    required GasNetwork network,
    required GasProperties gas,
    required double supplyGaugePressurePa,
    required Map<String, EquivalentLengthResult> lengthsBySegment,
    required Map<String, double> elevationsByNodeM,
  }) {
    return _calculate(
      network: network,
      gas: gas,
      supplyGaugePressurePa: supplyGaugePressurePa,
      lengthsBySegment: lengthsBySegment,
      elevationsByNodeM: elevationsByNodeM,
    );
  }

  static NetworkPressureResult _calculate({
    required GasNetwork network,
    required GasProperties gas,
    required double supplyGaugePressurePa,
    required Map<String, EquivalentLengthResult> lengthsBySegment,
    required Map<String, double>? elevationsByNodeM,
  }) {
    _validateSupplyPressure(supplyGaugePressurePa);

    final topology = NetworkTopologyCalculator.analyze(network);

    if (topology.totalInstalledPowerKw <= 0) {
      throw UnsupportedError('The network has no installed demand.');
    }

    final elevations = _resolveElevations(network, elevationsByNodeM);

    final supplyElevation = elevations[network.supplyNodeId]!;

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

    // Validate all segments before pressure propagation.
    for (final segment in network.segments) {
      final length = lengths[segment.id];

      if (length == null) {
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

      _validatePipeReference(length, segment.id);

      final heightDifference =
          elevations[segment.toNodeId]! - elevations[segment.fromNodeId]!;

      if (!heightDifference.isFinite) {
        throw StateError('Invalid elevation difference at ${segment.id}.');
      }

      if (heightDifference.abs() > length.physicalLengthM) {
        throw ArgumentError(
          'Elevation difference exceeds physical '
          'length at segment ${segment.id}.',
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

      final heightDifference =
          elevations[nodeId]! - elevations[segment.fromNodeId]!;

      final inletPressure = remainingPressures[segment.fromNodeId];

      if (inletPressure == null) {
        cumulativeLosses[nodeId] = null;
        remainingPressures[nodeId] = null;

        results[segment.id] = SegmentPressureResult._(
          segment: segment,
          length: length,
          installedPowerKw: power,
          heightDifferenceM: heightDifference,
          partialLoss: null,
          availability: null,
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
          'Accumulated friction loss is not finite '
          'at segment ${segment.id}.',
        );
      }

      // Use cumulative friction and elevation relative
      // to the supply to avoid counting height twice.
      final availability = PressureAvailabilityCalculator.calculate(
        gas: gas,
        supplyGaugePressurePa: supplyGaugePressurePa,
        cumulativeFrictionLossPa: cumulativeLoss,
        heightDifferenceM: elevations[nodeId]! - supplyElevation,
      );

      final availablePressure = availability.estimatedGaugePressurePa;

      final SegmentPressureStatus status;

      if (availability.pressureExhausted) {
        status = SegmentPressureStatus.pressureExhausted;
      } else if (availability.outsideUpperPressureRange) {
        status = SegmentPressureStatus.outsidePressureRange;
      } else {
        status = SegmentPressureStatus.calculated;
      }

      cumulativeLosses[nodeId] = cumulativeLoss;
      remainingPressures[nodeId] = availablePressure;

      results[segment.id] = SegmentPressureResult._(
        segment: segment,
        length: length,
        installedPowerKw: power,
        heightDifferenceM: heightDifference,
        partialLoss: partialLoss,
        availability: availability,
        cumulativeLossPa: cumulativeLoss,
        remainingGaugePressurePa: availablePressure,
        status: status,
      );
    }

    return NetworkPressureResult._(
      topology: topology,
      gas: gas,
      supplyGaugePressurePa: supplyGaugePressurePa,
      hasExplicitElevations: elevationsByNodeM != null,
      elevationsByNodeM: elevations,
      resultsBySegment: results,
      cumulativeLossByNodePa: cumulativeLosses,
      remainingPressureByNodePa: remainingPressures,
    );
  }

  static Map<String, double> _resolveElevations(
    GasNetwork network,
    Map<String, double>? input,
  ) {
    final nodeIds = network.nodes.map((node) => node.id).toSet();

    if (input == null) {
      return {for (final id in nodeIds) id: 0.0};
    }

    final elevations = Map<String, double>.of(input);

    for (final id in elevations.keys) {
      if (!nodeIds.contains(id)) {
        throw ArgumentError('Elevation references unknown node $id.');
      }
    }

    for (final id in nodeIds) {
      final elevation = elevations[id];

      if (elevation == null) {
        throw UnsupportedError('Elevation is missing for node $id.');
      }

      if (!elevation.isFinite) {
        throw ArgumentError('Elevation must be finite at node $id.');
      }
    }

    final supplyElevation = elevations[network.supplyNodeId]!;

    for (final elevation in elevations.values) {
      if (!(elevation - supplyElevation).isFinite) {
        throw StateError('Relative elevation is not finite.');
      }
    }

    return elevations;
  }

  static void _validatePipeReference(
    EquivalentLengthResult length,
    String segmentId,
  ) {
    final pipe = PipeReferenceTable.getPipe(
      series: length.pipeSeries,
      size: length.nominalSize,
    );

    final friction = PipeReferenceTable.frictionFactorK(length.nominalSize);

    if (pipe == null || friction == null) {
      throw UnsupportedError(
        'Incomplete pipe reference at segment $segmentId.',
      );
    }

    if (length.pipeSeries == ReferencePipeSeries.steelSchedule40 &&
        PipeReferenceTable.steelDiameterPower5Mm5(length.nominalSize) == null) {
      throw UnsupportedError('Steel D^5 is missing at segment $segmentId.');
    }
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
