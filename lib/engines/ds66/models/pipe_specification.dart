import '../calculators/diameter_calculator.dart';

/// Pipe material families.
///
/// A material family does not imply regulatory approval.
enum PipeMaterial { copper, steel, polyethylene, multilayer }

/// Geometric and identification data for a pipe.
///
/// All dimensions are expressed in millimeters.
///
/// A pipe specification is not a certification
/// of suitability for a gas installation.
final class PipeSpecification {
  final PipeMaterial material;
  final String series;
  final String nominalDesignation;

  final double internalDiameterMm;
  final double? externalDiameterMm;
  final double? wallThicknessMm;

  final String source;

  PipeSpecification._({
    required this.material,
    required this.series,
    required this.nominalDesignation,
    required this.internalDiameterMm,
    required this.externalDiameterMm,
    required this.wallThicknessMm,
    required this.source,
  }) {
    _validateText(series, 'series');

    _validateText(nominalDesignation, 'nominalDesignation');

    _validateText(source, 'source');

    if (!internalDiameterMm.isFinite || internalDiameterMm <= 0) {
      throw ArgumentError.value(
        internalDiameterMm,
        'internalDiameterMm',
        'Internal diameter must be finite and positive.',
      );
    }
  }

  /// Creates a pipe specification using a documented
  /// internal diameter.
  factory PipeSpecification.fromInternalDiameter({
    required PipeMaterial material,
    required String series,
    required String nominalDesignation,
    required double internalDiameterMm,
    required String source,
  }) {
    return PipeSpecification._(
      material: material,
      series: series,
      nominalDesignation: nominalDesignation,
      internalDiameterMm: internalDiameterMm,
      externalDiameterMm: null,
      wallThicknessMm: null,
      source: source,
    );
  }

  /// Creates a pipe specification from documented
  /// external diameter and uniform wall thickness.
  factory PipeSpecification.fromDimensions({
    required PipeMaterial material,
    required String series,
    required String nominalDesignation,
    required double externalDiameterMm,
    required double wallThicknessMm,
    required String source,
  }) {
    final internalDiameterMm = DiameterCalculator.internalDiameterMm(
      externalDiameterMm: externalDiameterMm,
      wallThicknessMm: wallThicknessMm,
    );

    return PipeSpecification._(
      material: material,
      series: series,
      nominalDesignation: nominalDesignation,
      internalDiameterMm: internalDiameterMm,
      externalDiameterMm: externalDiameterMm,
      wallThicknessMm: wallThicknessMm,
      source: source,
    );
  }

  /// Indicates whether the internal diameter was
  /// calculated from the external dimensions.
  bool get isDiameterCalculated =>
      externalDiameterMm != null && wallThicknessMm != null;

  static void _validateText(String value, String name) {
    if (value.trim().isEmpty) {
      throw ArgumentError.value(value, name, 'Value cannot be empty.');
    }
  }
}
