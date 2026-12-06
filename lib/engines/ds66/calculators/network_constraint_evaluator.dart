import '../models/gas_appliance.dart';
import '../models/gas_properties.dart';
import 'network_pressure_calculator.dart';

/// Status of an individual arithmetic check.
enum ConstraintCheckStatus { met, notMet, unknown, reviewRequired }

/// Aggregate status of the implemented checks.
///
/// This is not a regulatory compliance certification.
enum NetworkConstraintStatus {
  withinCheckedLimits,
  outsideCheckedLimits,
  incomplete,
}

/// Rules evaluated at each appliance group.
enum AppliancePressureRule {
  gasType,
  minimumPressure,
  maximumPressure,
  referencePressureLoss,
}

/// Documented operating pressure requirements.
///
/// The appliance reference binds these requirements
/// to a specific appliance group in the network.
///
/// A source identifies the documentation but does
/// not independently establish its validity.
final class AppliancePressureRequirement {
  final GasAppliance appliance;
  final GasType gasType;

  final double? minimumPressurePa;
  final double? maximumPressurePa;

  final String source;

  AppliancePressureRequirement({
    required this.appliance,
    required this.gasType,
    required this.minimumPressurePa,
    required this.maximumPressurePa,
    required this.source,
  }) {
    if (source.trim().isEmpty) {
      throw ArgumentError.value(
        source,
        'source',
        'Pressure requirements need a documented source.',
      );
    }

    if (minimumPressurePa == null && maximumPressurePa == null) {
      throw ArgumentError('At least one pressure limit must be provided.');
    }

    for (final value in [minimumPressurePa, maximumPressurePa]) {
      if (value != null && (!value.isFinite || value <= 0)) {
        throw ArgumentError('Pressure limits must be finite and positive.');
      }
    }

    final minimum = minimumPressurePa;
    final maximum = maximumPressurePa;

    if (minimum != null && maximum != null && maximum <= minimum) {
      throw ArgumentError('Maximum pressure must exceed minimum pressure.');
    }
  }
}

/// Evaluation of one appliance group at a network node.
final class ApplianceConstraintResult {
  final String nodeId;
  final int applianceIndex;

  final GasAppliance appliance;
  final AppliancePressureRequirement? requirement;

  final double? estimatedPressurePa;

  final Map<AppliancePressureRule, ConstraintCheckStatus> checks;

  ApplianceConstraintResult._({
    required this.nodeId,
    required this.applianceIndex,
    required this.appliance,
    required this.requirement,
    required this.estimatedPressurePa,
    required Map<AppliancePressureRule, ConstraintCheckStatus> checks,
  }) : checks = Map.unmodifiable(checks);

  NetworkConstraintStatus get status => _aggregateStatus(checks.values);
}

/// Evaluation of the implemented network constraints.
///
/// This evaluation covers the calculated full-demand
/// scenario only. It does not evaluate static pressure,
/// minimum-flow conditions or installation safety.
final class NetworkConstraintResult {
  final NetworkPressureResult pressureResult;

  final List<ApplianceConstraintResult> applianceResults;

  final ConstraintCheckStatus elevationCheck;
  final ConstraintCheckStatus networkPressureRangeCheck;

  NetworkConstraintResult._({
    required this.pressureResult,
    required List<ApplianceConstraintResult> applianceResults,
    required this.elevationCheck,
    required this.networkPressureRangeCheck,
  }) : applianceResults = List<ApplianceConstraintResult>.unmodifiable(
         applianceResults,
       );

  NetworkConstraintStatus get status {
    return _aggregateStatus([
      elevationCheck,
      networkPressureRangeCheck,
      for (final result in applianceResults) ...result.checks.values,
    ]);
  }
}

/// Experimental evaluation of network pressure results.
///
/// References:
/// DS66/2007, Article 45.2.9, d.
/// DS66/2007, Table VIII.
/// DS66/2007, Article 104.2.1, where applicable.
///
/// Missing data never constitutes a successful check.
abstract final class NetworkConstraintEvaluator {
  static NetworkConstraintResult evaluate({
    required NetworkPressureResult pressureResult,
    required Map<String, List<AppliancePressureRequirement?>>
    requirementsByNode,
  }) {
    final network = pressureResult.topology.network;

    final consumptionNodes = {
      for (final node in network.nodes)
        if (node.appliances.isNotEmpty) node.id: node,
    };

    if (consumptionNodes.isEmpty) {
      throw UnsupportedError('There are no appliance groups to evaluate.');
    }

    // Validate requirement associations before evaluation.
    for (final entry in requirementsByNode.entries) {
      final node = consumptionNodes[entry.key];

      if (node == null) {
        throw ArgumentError(
          'Requirements reference an unknown or '
          'non-consumption node: ${entry.key}.',
        );
      }

      if (entry.value.length != node.appliances.length) {
        throw ArgumentError(
          'Requirement count does not match appliance '
          'groups at node ${node.id}.',
        );
      }

      for (var i = 0; i < entry.value.length; i++) {
        final requirement = entry.value[i];

        if (requirement != null &&
            !identical(requirement.appliance, node.appliances[i])) {
          throw ArgumentError(
            'Requirement does not match appliance '
            '$i at node ${node.id}.',
          );
        }
      }
    }

    final segmentsByDestination = {
      for (final segment in pressureResult.resultsBySegment.values)
        segment.segment.toNodeId: segment,
    };

    final results = <ApplianceConstraintResult>[];

    for (final node in consumptionNodes.values) {
      final segment = segmentsByDestination[node.id]!;

      final pressure = segment.remainingGaugePressurePa;

      final requirements = requirementsByNode[node.id];

      final lossCheck = _evaluatePressureLoss(segment);

      for (var i = 0; i < node.appliances.length; i++) {
        final appliance = node.appliances[i];
        final requirement = requirements?[i];

        final gasCheck = requirement == null
            ? ConstraintCheckStatus.unknown
            : requirement.gasType == pressureResult.gas.type
            ? ConstraintCheckStatus.met
            : ConstraintCheckStatus.notMet;

        final compatibleGas = gasCheck == ConstraintCheckStatus.met;

        results.add(
          ApplianceConstraintResult._(
            nodeId: node.id,
            applianceIndex: i,
            appliance: appliance,
            requirement: requirement,
            estimatedPressurePa: pressure,
            checks: {
              AppliancePressureRule.gasType: gasCheck,

              AppliancePressureRule.minimumPressure: _compareMinimum(
                compatibleGas ? pressure : null,
                requirement?.minimumPressurePa,
              ),

              AppliancePressureRule.maximumPressure: _compareMaximum(
                compatibleGas ? pressure : null,
                requirement?.maximumPressurePa,
              ),

              AppliancePressureRule.referencePressureLoss: lossCheck,
            },
          ),
        );
      }
    }

    final elevationCheck = pressureResult.hasExplicitElevations
        ? ConstraintCheckStatus.met
        : ConstraintCheckStatus.unknown;

    final hasOutOfRangePressure = pressureResult.resultsBySegment.values.any(
      (segment) =>
          segment.status == SegmentPressureStatus.pressureExhausted ||
          segment.status == SegmentPressureStatus.outsidePressureRange,
    );

    final networkPressureRangeCheck = hasOutOfRangePressure
        ? ConstraintCheckStatus.notMet
        : pressureResult.hasUnavailablePressure
        ? ConstraintCheckStatus.unknown
        : ConstraintCheckStatus.met;

    return NetworkConstraintResult._(
      pressureResult: pressureResult,
      applianceResults: results,
      elevationCheck: elevationCheck,
      networkPressureRangeCheck: networkPressureRangeCheck,
    );
  }

  static ConstraintCheckStatus _compareMinimum(
    double? pressure,
    double? minimum,
  ) {
    if (pressure == null || minimum == null) {
      return ConstraintCheckStatus.unknown;
    }

    return pressure > minimum
        ? ConstraintCheckStatus.met
        : ConstraintCheckStatus.notMet;
  }

  static ConstraintCheckStatus _compareMaximum(
    double? pressure,
    double? maximum,
  ) {
    if (pressure == null || maximum == null) {
      return ConstraintCheckStatus.unknown;
    }

    return pressure <= maximum
        ? ConstraintCheckStatus.met
        : ConstraintCheckStatus.notMet;
  }

  static ConstraintCheckStatus _evaluatePressureLoss(
    SegmentPressureResult segment,
  ) {
    final availability = segment.availability;

    if (availability == null) {
      return ConstraintCheckStatus.unknown;
    }

    final frictionExceeds = availability.frictionExceedsReferenceLimit;

    final netDropExceeds = availability.netDropExceedsReferenceLimit;

    if (frictionExceeds == null || netDropExceeds == null) {
      return ConstraintCheckStatus.unknown;
    }

    // Conservative experimental rule:
    // conflicting interpretations require review.
    if (frictionExceeds != netDropExceeds) {
      return ConstraintCheckStatus.reviewRequired;
    }

    return frictionExceeds
        ? ConstraintCheckStatus.notMet
        : ConstraintCheckStatus.met;
  }
}

NetworkConstraintStatus _aggregateStatus(
  Iterable<ConstraintCheckStatus> checks,
) {
  var hasIncompleteCheck = false;

  for (final check in checks) {
    if (check == ConstraintCheckStatus.notMet) {
      return NetworkConstraintStatus.outsideCheckedLimits;
    }

    if (check != ConstraintCheckStatus.met) {
      hasIncompleteCheck = true;
    }
  }

  return hasIncompleteCheck
      ? NetworkConstraintStatus.incomplete
      : NetworkConstraintStatus.withinCheckedLimits;
}
