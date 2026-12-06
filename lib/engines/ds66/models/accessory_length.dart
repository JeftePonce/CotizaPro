import '../tables/pipe_reference_table.dart';

/// Accessory categories used by the technical engine.
///
/// Category alone does not establish an equivalent
/// length or suitability for gas installations.
enum AccessoryType {
  elbow45,
  elbow90,
  teeStraight,
  teeBranch,
  valve,
  coupling,
  reducer,
  other,
}

/// A group of identical accessories with documented
/// equivalent length data.
///
/// Equivalent lengths must correspond to the selected
/// pipe series, nominal size and calculation method.
final class AccessoryLength {
  final AccessoryType type;
  final String designation;

  final ReferencePipeSeries pipeSeries;
  final PipeNominalSize nominalSize;

  final int quantity;
  final double? unitEquivalentLengthM;
  final String? source;

  AccessoryLength({
    required this.type,
    required this.designation,
    required this.pipeSeries,
    required this.nominalSize,
    required this.quantity,
    required this.unitEquivalentLengthM,
    required this.source,
  }) {
    if (designation.trim().isEmpty) {
      throw ArgumentError.value(
        designation,
        'designation',
        'Accessory designation cannot be empty.',
      );
    }

    if (quantity <= 0) {
      throw ArgumentError.value(
        quantity,
        'quantity',
        'Quantity must be positive.',
      );
    }

    final length = unitEquivalentLengthM;

    if (length != null) {
      if (!length.isFinite || length <= 0) {
        throw ArgumentError.value(
          length,
          'unitEquivalentLengthM',
          'Equivalent length must be finite and positive.',
        );
      }

      if (source == null || source!.trim().isEmpty) {
        throw ArgumentError('Documented equivalent lengths require a source.');
      }
    }
  }

  /// Indicates whether equivalent length data exists.
  ///
  /// A source does not automatically establish
  /// technical validity or regulatory compliance.
  bool get hasDocumentedLength => unitEquivalentLengthM != null;

  /// Returns the equivalent length of this group.
  ///
  /// Missing data is never replaced with zero.
  double? get totalEquivalentLengthM {
    final length = unitEquivalentLengthM;

    if (length == null) {
      return null;
    }

    final total = length * quantity;

    if (!total.isFinite || total <= 0) {
      throw StateError('Calculated accessory length is invalid.');
    }

    return total;
  }
}
