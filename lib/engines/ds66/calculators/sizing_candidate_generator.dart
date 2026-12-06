import '../models/accessory_length.dart';
import '../models/sizing_accessory.dart';
import '../tables/pipe_reference_table.dart';
import 'equivalent_length_calculator.dart';

/// Reasons why a pipe size cannot be evaluated.
///
/// An exclusion does not imply that a pipe is
/// prohibited by regulations.
enum CandidateExclusionReason {
  missingInternalDiameter,
  missingFrictionFactor,
  missingSteelDiameterPower5,
  missingAccessoryReference,
}

/// Technical information about an excluded candidate.
final class CandidateExclusion {
  final PipeNominalSize nominalSize;

  final List<CandidateExclusionReason> reasons;
  final List<String> missingAccessoryDesignations;

  CandidateExclusion._({
    required this.nominalSize,
    required Iterable<CandidateExclusionReason> reasons,
    required Iterable<String> missingAccessoryDesignations,
  }) : reasons = List<CandidateExclusionReason>.unmodifiable(reasons),
       missingAccessoryDesignations = List<String>.unmodifiable(
         missingAccessoryDesignations,
       );
}

/// Immutable candidate generation result.
///
/// Candidates contain the required reference data
/// for the supported arithmetic method.
/// They are not approved installation designs.
final class SizingCandidateSet {
  final ReferencePipeSeries pipeSeries;
  final double physicalLengthM;

  final List<EquivalentLengthResult> candidates;

  final Map<PipeNominalSize, CandidateExclusion> exclusionsBySize;

  SizingCandidateSet._({
    required this.pipeSeries,
    required this.physicalLengthM,
    required Iterable<EquivalentLengthResult> candidates,
    required Map<PipeNominalSize, CandidateExclusion> exclusionsBySize,
  }) : candidates = List<EquivalentLengthResult>.unmodifiable(candidates),
       exclusionsBySize = Map<PipeNominalSize, CandidateExclusion>.unmodifiable(
         exclusionsBySize,
       );

  bool get hasCandidates => candidates.isNotEmpty;

  bool get hasExcludedCandidates => exclusionsBySize.isNotEmpty;

  int get consideredSizeCount => candidates.length + exclusionsBySize.length;
}

/// Generates size-specific candidates for a pipe segment.
///
/// Supported dimensions are obtained from the existing
/// regulatory reference table.
///
/// Accessory references must be provided explicitly.
/// This generator does not verify technical documents
/// or certify product compatibility.
abstract final class SizingCandidateGenerator {
  static SizingCandidateSet generate({
    required ReferencePipeSeries pipeSeries,
    required double physicalLengthM,
    required bool inventoryComplete,
    required Iterable<SizingAccessory> accessories,
    Iterable<PipeNominalSize>? allowedSizes,
  }) {
    if (!physicalLengthM.isFinite || physicalLengthM <= 0) {
      throw ArgumentError.value(
        physicalLengthM,
        'physicalLengthM',
        'Physical length must be finite and positive.',
      );
    }

    if (!inventoryComplete) {
      throw UnsupportedError('The accessory inventory is incomplete.');
    }

    final accessoryList = List<SizingAccessory>.unmodifiable(accessories);

    for (final accessory in accessoryList) {
      if (accessory.pipeSeries != pipeSeries) {
        throw ArgumentError(
          'Accessory ${accessory.designation} '
          'does not match the selected pipe series.',
        );
      }
    }

    final sizes = List<PipeNominalSize>.of(
      allowedSizes ?? PipeNominalSize.values,
    );

    if (sizes.isEmpty) {
      throw ArgumentError('At least one nominal size must be considered.');
    }

    if (sizes.toSet().length != sizes.length) {
      throw ArgumentError('Duplicate nominal sizes are not allowed.');
    }

    // Evaluate smaller nominal sizes first.
    sizes.sort((first, second) => first.index.compareTo(second.index));

    final candidates = <EquivalentLengthResult>[];

    final exclusions = <PipeNominalSize, CandidateExclusion>{};

    for (final size in sizes) {
      final reasons = <CandidateExclusionReason>[];
      final missingAccessories = <String>[];

      final pipe = PipeReferenceTable.getPipe(series: pipeSeries, size: size);

      if (pipe == null) {
        reasons.add(CandidateExclusionReason.missingInternalDiameter);
      }

      final friction = PipeReferenceTable.frictionFactorK(size);

      if (friction == null) {
        reasons.add(CandidateExclusionReason.missingFrictionFactor);
      }

      if (pipeSeries == ReferencePipeSeries.steelSchedule40 &&
          PipeReferenceTable.steelDiameterPower5Mm5(size) == null) {
        reasons.add(CandidateExclusionReason.missingSteelDiameterPower5);
      }

      final resolvedAccessories = <AccessoryLength>[];

      for (final accessory in accessoryList) {
        final resolved = accessory.resolve(size);

        if (resolved == null) {
          missingAccessories.add(accessory.designation);
        } else {
          resolvedAccessories.add(resolved);
        }
      }

      if (missingAccessories.isNotEmpty) {
        reasons.add(CandidateExclusionReason.missingAccessoryReference);
      }

      if (reasons.isNotEmpty) {
        exclusions[size] = CandidateExclusion._(
          nominalSize: size,
          reasons: reasons,
          missingAccessoryDesignations: missingAccessories,
        );

        continue;
      }

      final candidate = EquivalentLengthCalculator.calculate(
        pipeSeries: pipeSeries,
        nominalSize: size,
        physicalLengthM: physicalLengthM,
        inventoryComplete: true,
        accessories: resolvedAccessories,
      );

      candidates.add(candidate);
    }

    return SizingCandidateSet._(
      pipeSeries: pipeSeries,
      physicalLengthM: physicalLengthM,
      candidates: candidates,
      exclusionsBySize: exclusions,
    );
  }
}
