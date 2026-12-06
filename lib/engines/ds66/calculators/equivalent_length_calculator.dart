import '../models/accessory_length.dart';
import '../tables/pipe_reference_table.dart';

/// Result of an equivalent length calculation.
///
/// Physical length and calculation length are kept
/// separate for technical and commercial purposes.
final class EquivalentLengthResult {
  final ReferencePipeSeries pipeSeries;
  final PipeNominalSize nominalSize;

  final double physicalLengthM;
  final double additionalLengthM;
  final double calculationLengthM;

  final List<AccessoryLength> accessories;

  const EquivalentLengthResult._({
    required this.pipeSeries,
    required this.nominalSize,
    required this.physicalLengthM,
    required this.additionalLengthM,
    required this.calculationLengthM,
    required this.accessories,
  });

  bool get hasAccessories => accessories.isNotEmpty;
}

/// Experimental equivalent length calculator.
///
/// DS66/2007, Article 45.2.9, c.2 requires
/// considering pipe length and accessory quantities.
///
/// This calculator aggregates documented equivalent
/// lengths. It does not establish that a particular
/// equivalent length method is applicable.
abstract final class EquivalentLengthCalculator {
  static EquivalentLengthResult calculate({
    required ReferencePipeSeries pipeSeries,
    required PipeNominalSize nominalSize,
    required double physicalLengthM,
    required bool inventoryComplete,
    required Iterable<AccessoryLength> accessories,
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

    final accessoryList = List<AccessoryLength>.unmodifiable(accessories);

    var additionalLengthM = 0.0;

    for (final accessory in accessoryList) {
      if (accessory.pipeSeries != pipeSeries ||
          accessory.nominalSize != nominalSize) {
        throw UnsupportedError(
          'Accessory ${accessory.designation} does not '
          'match the selected pipe specification.',
        );
      }

      final equivalentLength = accessory.totalEquivalentLengthM;

      if (equivalentLength == null) {
        throw UnsupportedError(
          'Equivalent length data is missing for '
          '${accessory.designation}.',
        );
      }

      additionalLengthM += equivalentLength;

      if (!additionalLengthM.isFinite) {
        throw StateError('Total accessory length is not finite.');
      }
    }

    final calculationLengthM = physicalLengthM + additionalLengthM;

    if (!calculationLengthM.isFinite || calculationLengthM <= 0) {
      throw StateError('Calculated total length is invalid.');
    }

    return EquivalentLengthResult._(
      pipeSeries: pipeSeries,
      nominalSize: nominalSize,
      physicalLengthM: physicalLengthM,
      additionalLengthM: additionalLengthM,
      calculationLengthM: calculationLengthM,
      accessories: accessoryList,
    );
  }
}
