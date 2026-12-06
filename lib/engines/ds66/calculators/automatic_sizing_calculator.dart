import '../models/accessory_length.dart';
import '../models/gas_network.dart';
import '../models/gas_properties.dart';
import '../tables/pipe_reference_table.dart';
import 'equivalent_length_calculator.dart';
import 'network_constraint_evaluator.dart';
import 'network_pressure_calculator.dart';
import 'network_topology_calculator.dart';

/// Outcome of a bounded experimental sizing search.
enum AutomaticSizingStatus {
  candidateFound,
  noCandidateFound,
  incompleteEvaluation,
  evaluationLimitReached,
}

/// Immutable result of an automatic sizing search.
///
/// A candidate is not a certified installation design.
/// No economic or global optimality is guaranteed.
final class AutomaticSizingResult {
  final AutomaticSizingStatus status;

  final int evaluatedConfigurations;
  final int incompleteConfigurations;

  final Map<String, EquivalentLengthResult>? selectedLengthsBySegment;

  final NetworkConstraintResult? evaluation;

  AutomaticSizingResult._({
    required this.status,
    required this.evaluatedConfigurations,
    required this.incompleteConfigurations,
    required Map<String, EquivalentLengthResult>? selectedLengthsBySegment,
    required this.evaluation,
  }) : selectedLengthsBySegment = selectedLengthsBySegment == null
           ? null
           : Map<String, EquivalentLengthResult>.unmodifiable(
               selectedLengthsBySegment,
             );

  bool get hasCandidate => status == AutomaticSizingStatus.candidateFound;

  bool get searchExhausted =>
      status == AutomaticSizingStatus.noCandidateFound ||
      status == AutomaticSizingStatus.incompleteEvaluation;
}

/// Experimental bounded search over pipe configurations.
///
/// Scope:
/// - Single-supply rooted directed trees.
/// - Full installed demand.
/// - Explicit node elevations.
/// - Documented candidate pipe specifications.
/// - Candidate-specific equivalent lengths.
/// - Existing arithmetic constraint evaluator.
///
/// Candidate order determines search preference.
/// This is not an economic optimization algorithm.
abstract final class AutomaticSizingCalculator {
  static const int defaultEvaluationLimit = 1000;
  static const int maximumEvaluationLimit = 10000;

  static AutomaticSizingResult search({
    required GasNetwork network,
    required GasProperties gas,
    required double supplyGaugePressurePa,
    required Map<String, double> elevationsByNodeM,
    required Map<String, List<EquivalentLengthResult>> candidatesBySegment,
    required Map<String, List<AppliancePressureRequirement?>>
    requirementsByNode,
    int maxEvaluations = defaultEvaluationLimit,
  }) {
    if (maxEvaluations <= 0 || maxEvaluations > maximumEvaluationLimit) {
      throw ArgumentError.value(
        maxEvaluations,
        'maxEvaluations',
        'Evaluation limit must be between 1 and '
            '$maximumEvaluationLimit.',
      );
    }

    final topology = NetworkTopologyCalculator.analyze(network);

    if (topology.totalInstalledPowerKw <= 0) {
      throw UnsupportedError('The network has no installed demand.');
    }

    final segmentIds = network.segments
        .map((segment) => segment.id)
        .toList(growable: false);

    final candidates = _prepareCandidates(segmentIds, candidatesBySegment);

    final indices = List<int>.filled(segmentIds.length, 0);

    var evaluated = 0;
    var incomplete = 0;

    while (evaluated < maxEvaluations) {
      final selection = <String, EquivalentLengthResult>{
        for (var i = 0; i < segmentIds.length; i++)
          segmentIds[i]: candidates[i][indices[i]],
      };

      final pressure =
          NetworkPressureCalculator.calculateFullDemandWithElevations(
            network: network,
            gas: gas,
            supplyGaugePressurePa: supplyGaugePressurePa,
            lengthsBySegment: selection,
            elevationsByNodeM: elevationsByNodeM,
          );

      final evaluation = NetworkConstraintEvaluator.evaluate(
        pressureResult: pressure,
        requirementsByNode: requirementsByNode,
      );

      evaluated++;

      if (evaluation.status == NetworkConstraintStatus.withinCheckedLimits) {
        return AutomaticSizingResult._(
          status: AutomaticSizingStatus.candidateFound,
          evaluatedConfigurations: evaluated,
          incompleteConfigurations: incomplete,
          selectedLengthsBySegment: selection,
          evaluation: evaluation,
        );
      }

      if (evaluation.status == NetworkConstraintStatus.incomplete) {
        incomplete++;
      }

      final hasNext = _advanceIndices(indices, candidates);

      if (!hasNext) {
        return AutomaticSizingResult._(
          status: incomplete > 0
              ? AutomaticSizingStatus.incompleteEvaluation
              : AutomaticSizingStatus.noCandidateFound,
          evaluatedConfigurations: evaluated,
          incompleteConfigurations: incomplete,
          selectedLengthsBySegment: null,
          evaluation: null,
        );
      }
    }

    return AutomaticSizingResult._(
      status: AutomaticSizingStatus.evaluationLimitReached,
      evaluatedConfigurations: evaluated,
      incompleteConfigurations: incomplete,
      selectedLengthsBySegment: null,
      evaluation: null,
    );
  }

  /// Builds immutable candidate lists and validates
  /// their consistency before starting the search.
  static List<List<EquivalentLengthResult>> _prepareCandidates(
    List<String> segmentIds,
    Map<String, List<EquivalentLengthResult>> input,
  ) {
    final knownIds = segmentIds.toSet();

    for (final id in input.keys) {
      if (!knownIds.contains(id)) {
        throw ArgumentError('Candidates reference unknown segment $id.');
      }
    }

    final result = <List<EquivalentLengthResult>>[];

    for (final id in segmentIds) {
      final values = input[id];

      if (values == null || values.isEmpty) {
        throw UnsupportedError('No sizing candidates for segment $id.');
      }

      final snapshot = List<EquivalentLengthResult>.unmodifiable(values);

      final baseline = snapshot.first;

      final sizes = <PipeNominalSize>{};

      for (final candidate in snapshot) {
        if (candidate.physicalLengthM != baseline.physicalLengthM) {
          throw ArgumentError(
            'Candidates must share the same physical '
            'length at segment $id.',
          );
        }

        if (candidate.pipeSeries != baseline.pipeSeries) {
          throw ArgumentError(
            'Candidates must share the same pipe '
            'series at segment $id.',
          );
        }

        if (!sizes.add(candidate.nominalSize)) {
          throw ArgumentError('Duplicate nominal size at segment $id.');
        }

        if (!_sameAccessoryInventory(baseline, candidate)) {
          throw ArgumentError(
            'Candidate accessory quantities differ '
            'at segment $id.',
          );
        }

        _validatePipeReference(candidate, id);
      }

      result.add(snapshot);
    }

    return List<List<EquivalentLengthResult>>.unmodifiable(result);
  }

  /// Compares accessory categories and quantities.
  ///
  /// Equivalent lengths may differ between pipe sizes.
  /// This does not independently validate fitting models
  /// or the applicability of their technical sources.
  static bool _sameAccessoryInventory(
    EquivalentLengthResult first,
    EquivalentLengthResult second,
  ) {
    final firstCounts = _accessoryCounts(first);
    final secondCounts = _accessoryCounts(second);

    if (firstCounts.length != secondCounts.length) {
      return false;
    }

    for (final entry in firstCounts.entries) {
      if (secondCounts[entry.key] != entry.value) {
        return false;
      }
    }

    return true;
  }

  static Map<AccessoryType, int> _accessoryCounts(
    EquivalentLengthResult length,
  ) {
    final result = <AccessoryType, int>{};

    for (final accessory in length.accessories) {
      result.update(
        accessory.type,
        (quantity) => quantity + accessory.quantity,
        ifAbsent: () => accessory.quantity,
      );
    }

    return result;
  }

  static void _validatePipeReference(
    EquivalentLengthResult candidate,
    String segmentId,
  ) {
    final pipe = PipeReferenceTable.getPipe(
      series: candidate.pipeSeries,
      size: candidate.nominalSize,
    );

    final friction = PipeReferenceTable.frictionFactorK(candidate.nominalSize);

    if (pipe == null || friction == null) {
      throw UnsupportedError(
        'Incomplete candidate pipe reference '
        'at segment $segmentId.',
      );
    }

    if (candidate.pipeSeries == ReferencePipeSeries.steelSchedule40 &&
        PipeReferenceTable.steelDiameterPower5Mm5(candidate.nominalSize) ==
            null) {
      throw UnsupportedError('Missing steel D^5 at segment $segmentId.');
    }
  }

  /// Advances a mixed-radix counter.
  ///
  /// The final segment changes first.
  /// Returns false when every combination was visited.
  static bool _advanceIndices(
    List<int> indices,
    List<List<EquivalentLengthResult>> candidates,
  ) {
    for (var i = indices.length - 1; i >= 0; i--) {
      indices[i]++;

      if (indices[i] < candidates[i].length) {
        return true;
      }

      indices[i] = 0;
    }

    return false;
  }
}
