/// Supported gas families.
enum GasType { townGas, catalyticLpg, lpg, naturalGas }

/// Origin of the physical properties.
///
/// Supplier data is not automatically considered verified.
enum GasPropertiesOrigin { regulatoryReference, supplierData }

/// Physical properties of a gas.
///
/// Relative density is dimensionless.
/// Higher heating value is expressed in MJ/m³.
/// Reference temperature is expressed in °C.
/// Reference pressure is absolute and expressed in kPa.
final class GasProperties {
  final GasType type;
  final double relativeDensity;
  final double higherHeatingValueMjPerM3;
  final double referenceTemperatureC;
  final double referencePressureKpa;
  final GasPropertiesOrigin origin;
  final String source;

  GasProperties({
    required this.type,
    required this.relativeDensity,
    required this.higherHeatingValueMjPerM3,
    required this.referenceTemperatureC,
    required this.referencePressureKpa,
    required this.origin,
    required this.source,
  }) {
    _validatePositive(relativeDensity, 'relativeDensity');

    _validatePositive(higherHeatingValueMjPerM3, 'higherHeatingValueMjPerM3');

    _validatePositive(referencePressureKpa, 'referencePressureKpa');

    if (!referenceTemperatureC.isFinite || referenceTemperatureC <= -273.15) {
      throw ArgumentError.value(
        referenceTemperatureC,
        'referenceTemperatureC',
        'Temperature must be finite and above absolute zero.',
      );
    }

    if (source.trim().isEmpty) {
      throw ArgumentError.value(
        source,
        'source',
        'A data source must be provided.',
      );
    }
  }

  /// Indicates whether these properties are reference values.
  bool get isReference => origin == GasPropertiesOrigin.regulatoryReference;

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
