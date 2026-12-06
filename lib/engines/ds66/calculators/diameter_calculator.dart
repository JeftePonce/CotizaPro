/// Geometric calculations for circular pipes.
///
/// All diameters and wall thicknesses are expressed
/// in millimeters (mm).
///
/// These calculations do not determine whether a pipe
/// is suitable or authorized for a gas installation.
abstract final class DiameterCalculator {
  /// Calculates the internal diameter of a circular pipe
  /// with uniform wall thickness.
  ///
  /// Formula:
  /// Di = De - 2e
  static double internalDiameterMm({
    required double externalDiameterMm,
    required double wallThicknessMm,
  }) {
    _validatePositive(externalDiameterMm, 'externalDiameterMm');

    _validatePositive(wallThicknessMm, 'wallThicknessMm');

    if (wallThicknessMm >= externalDiameterMm / 2) {
      throw ArgumentError.value(
        wallThicknessMm,
        'wallThicknessMm',
        'Wall thickness must be less than half '
            'the external diameter.',
      );
    }

    final diameter = externalDiameterMm - 2 * wallThicknessMm;

    if (!diameter.isFinite || diameter <= 0) {
      throw StateError('Calculated internal diameter is invalid.');
    }

    return diameter;
  }

  static void _validatePositive(double value, String name) {
    if (!value.isFinite || value <= 0) {
      throw ArgumentError.value(
        value,
        name,
        'Value must be finite and positive.',
      );
    }
  }
}
