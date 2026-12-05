/// Power units expressed relative to kilowatts.
///
/// Caloric conversions use the International Table calorie:
/// 1 cal (IT) = 4.1868 joules.
///
/// Reference:
/// NIST Special Publication 811, Appendix B.
enum PowerUnit {
  watt(0.001),
  kilowatt(1.0),
  kilocaloriePerHour(0.001163),
  megacaloriePerHour(1.163);

  const PowerUnit(this.toKilowatts);

  final double toKilowatts;
}

/// Pressure units expressed relative to pascals.
enum PressureUnit {
  pascal(1.0),
  kilopascal(1000.0),
  millibar(100.0),
  bar(100000.0);

  const PressureUnit(this.toPascals);

  final double toPascals;
}

/// Length units expressed relative to meters.
enum LengthUnit {
  millimeter(0.001),
  centimeter(0.01),
  meter(1.0);

  const LengthUnit(this.toMeters);

  final double toMeters;
}

/// Converts engineering units without intermediate rounding.
///
/// This class is independent of Flutter and external services.
abstract final class UnitConverter {
  /// Converts power between supported units.
  static double power(
    double value, {
    required PowerUnit from,
    required PowerUnit to,
  }) {
    return _convert(
      value,
      fromFactor: from.toKilowatts,
      toFactor: to.toKilowatts,
      allowNegative: false,
    );
  }

  /// Converts pressure between supported units.
  ///
  /// Negative values are allowed to represent signed
  /// pressure differences.
  static double pressure(
    double value, {
    required PressureUnit from,
    required PressureUnit to,
  }) {
    return _convert(
      value,
      fromFactor: from.toPascals,
      toFactor: to.toPascals,
      allowNegative: true,
    );
  }

  /// Converts length between supported units.
  static double length(
    double value, {
    required LengthUnit from,
    required LengthUnit to,
  }) {
    return _convert(
      value,
      fromFactor: from.toMeters,
      toFactor: to.toMeters,
      allowNegative: false,
    );
  }

  static double _convert(
    double value, {
    required double fromFactor,
    required double toFactor,
    required bool allowNegative,
  }) {
    if (!value.isFinite) {
      throw ArgumentError.value(value, 'value', 'Value must be finite.');
    }

    if (!allowNegative && value < 0) {
      throw ArgumentError.value(value, 'value', 'Value cannot be negative.');
    }

    final result = value * (fromFactor / toFactor);

    if (!result.isFinite) {
      throw StateError('Converted value is not finite.');
    }

    return result;
  }
}
