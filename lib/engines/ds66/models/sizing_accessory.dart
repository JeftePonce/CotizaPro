import '../tables/pipe_reference_table.dart';
import 'accessory_length.dart';

/// Documented equivalent length for one accessory.
///
/// A source identifies the documentation but does not
/// independently establish its technical applicability.
final class AccessoryEquivalentReference {
  final double unitEquivalentLengthM;
  final String source;

  AccessoryEquivalentReference({
    required this.unitEquivalentLengthM,
    required this.source,
  }) {
    if (!unitEquivalentLengthM.isFinite || unitEquivalentLengthM <= 0) {
      throw ArgumentError.value(
        unitEquivalentLengthM,
        'unitEquivalentLengthM',
        'Equivalent length must be finite and positive.',
      );
    }

    if (source.trim().isEmpty) {
      throw ArgumentError.value(
        source,
        'source',
        'A technical source is required.',
      );
    }
  }
}

/// Accessory inventory used during candidate generation.
///
/// The quantity and category remain fixed.
/// Equivalent length data may vary with nominal size.
final class SizingAccessory {
  final AccessoryType type;
  final String designation;
  final ReferencePipeSeries pipeSeries;
  final int quantity;

  final Map<PipeNominalSize, AccessoryEquivalentReference> referencesBySize;

  SizingAccessory({
    required this.type,
    required this.designation,
    required this.pipeSeries,
    required this.quantity,
    required Map<PipeNominalSize, AccessoryEquivalentReference>
    referencesBySize,
  }) : referencesBySize = Map.unmodifiable(referencesBySize) {
    if (designation.trim().isEmpty) {
      throw ArgumentError.value(
        designation,
        'designation',
        'Designation cannot be empty.',
      );
    }

    if (quantity <= 0) {
      throw ArgumentError.value(
        quantity,
        'quantity',
        'Quantity must be positive.',
      );
    }
  }

  /// Returns size-specific accessory data.
  ///
  /// Missing information is never inferred from
  /// another nominal size.
  AccessoryLength? resolve(PipeNominalSize size) {
    final reference = referencesBySize[size];

    if (reference == null) {
      return null;
    }

    return AccessoryLength(
      type: type,
      designation: designation,
      pipeSeries: pipeSeries,
      nominalSize: size,
      quantity: quantity,
      unitEquivalentLengthM: reference.unitEquivalentLengthM,
      source: reference.source,
    );
  }
}
