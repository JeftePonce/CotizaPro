import '../models/pipe_specification.dart';

/// Meaning of the wall thickness published by a source.
enum WallThicknessBasis { declared, minimum, unknown }

/// Reasons why a complementary reference is not
/// available for hydraulic calculation.
enum ComplementaryPipeBlocker {
  hydraulicMethodNotValidated,
  minimumWallThicknessOnly,
  missingDimensions,
  manufacturerSizingDocumentationMissing,
}

/// Manufacturer or product reference.
///
/// Dimensional information does not establish
/// suitability for a gas installation.
///
/// These references are intentionally excluded from
/// the current hydraulic calculation method.
final class ComplementaryPipeReference {
  final String id;
  final String brand;

  final PipeMaterial material;
  final String series;
  final String nominalDesignation;

  final double? externalDiameterMm;
  final double? wallThicknessMm;
  final WallThicknessBasis wallThicknessBasis;

  final String source;
  final String? productRegistryReference;

  const ComplementaryPipeReference._({
    required this.id,
    required this.brand,
    required this.material,
    required this.series,
    required this.nominalDesignation,
    required this.externalDiameterMm,
    required this.wallThicknessMm,
    required this.wallThicknessBasis,
    required this.source,
    this.productRegistryReference,
  });

  /// Returns calculated geometry only when dimensions
  /// are declared and the thickness is not merely
  /// a documented minimum.
  ///
  /// This is a geometric result, not a validated
  /// hydraulic diameter.
  PipeSpecification? get declaredGeometry {
    final diameter = externalDiameterMm;
    final thickness = wallThicknessMm;

    if (diameter == null ||
        thickness == null ||
        wallThicknessBasis != WallThicknessBasis.declared) {
      return null;
    }

    return PipeSpecification.fromDimensions(
      material: material,
      series: series,
      nominalDesignation: nominalDesignation,
      externalDiameterMm: diameter,
      wallThicknessMm: thickness,
      source: source,
    );
  }

  /// Indicates whether the current experimental engine
  /// supports calculations for this product reference.
  ///
  /// This does not establish regulatory compliance
  /// or professional validation.
  bool get supportsHydraulicCalculation =>
      material == PipeMaterial.copper &&
      series == 'Type K' &&
      declaredGeometry != null;

  /// All complementary references require professional
  /// validation before use in actual installation designs.
  bool get requiresProfessionalValidation => true;

  /// Explains why experimental hydraulic calculation
  /// is unavailable for a product reference.
  List<ComplementaryPipeBlocker> get hydraulicBlockers {
    return List<ComplementaryPipeBlocker>.unmodifiable([
      if (!supportsHydraulicCalculation)
        ComplementaryPipeBlocker.hydraulicMethodNotValidated,

      if (wallThicknessBasis == WallThicknessBasis.minimum)
        ComplementaryPipeBlocker.minimumWallThicknessOnly,

      if (externalDiameterMm == null || wallThicknessMm == null)
        ComplementaryPipeBlocker.missingDimensions,

      if (material == PipeMaterial.multilayer)
        ComplementaryPipeBlocker.manufacturerSizingDocumentationMissing,
    ]);
  }
}

/// Versioned complementary technical catalog.
///
/// Contains only documented product references.
///
/// No friction factors, pressure loss coefficients
/// or unsupported installation approvals are inferred.
abstract final class ComplementaryPipeCatalog {
  static const String version = '1.1.0';
  static const String reviewedOn = '2026-12-06';

  static const String _vinilitSource =
      'https://grupoaliaxis.s3.us-east-2.amazonaws.com/'
      'vinilit/descargas/infraestructura/'
      'sistema-gas-natural/tuberia-y-accesorios-de-gas/'
      'Vinilit%20by%20aliaxis_Ficha_Gas.pdf#page=2';

  static const String _riifoSource =
      'https://ww6.sec.cl/qr/qr.do?a=prod&i=0000000538643';

  static final List<ComplementaryPipeReference> _entries =
      List<ComplementaryPipeReference>.unmodifiable([
        // Conmetal copper Type K.
        // Dimensions as declared in the product pages.
        _copperK(
          id: 'conmetal-k-012',
          designation: '1/2"',
          externalDiameterMm: 15.875,
          wallThicknessMm: 1.245,
          source: 'https://conmetalltda.cl/caneria-cobre-12-x-6m-k',
        ),
        _copperK(
          id: 'conmetal-k-034',
          designation: '3/4"',
          externalDiameterMm: 22.225,
          wallThicknessMm: 1.651,
          source: 'https://conmetalltda.cl/caneria-cobre-34-x-6m-k',
        ),
        _copperK(
          id: 'conmetal-k-100',
          designation: '1"',
          externalDiameterMm: 28.575,
          wallThicknessMm: 1.651,
          source: 'https://conmetalltda.cl/caneria-cobre-1-x-6m-k',
        ),
        _copperK(
          id: 'conmetal-k-112',
          designation: '1 1/2"',
          externalDiameterMm: 41.275,
          wallThicknessMm: 1.829,
          source: 'https://conmetalltda.cl/caneria-cobre-1-12-x-6m-k',
        ),

        // Vinilit PE 100.
        // External nominal diameters and minimum
        // wall thicknesses from the manufacturer sheet.
        _vinilitPe100(20, 3.0),
        _vinilitPe100(25, 3.0),
        _vinilitPe100(32, 3.0),
        _vinilitPe100(40, 3.7),
        _vinilitPe100(50, 4.6),
        _vinilitPe100(63, 5.8),

        // Product identified in the public SEC registry.
        // Nominal designation does not establish
        // the actual external or internal diameter.
        const ComplementaryPipeReference._(
          id: 'riifo-1620-pex-al-pex',
          brand: 'RIIFO',
          material: PipeMaterial.multilayer,
          series: 'PEX-AL-PEX',
          nominalDesignation: '1620 / DN 20 mm',
          externalDiameterMm: null,
          wallThicknessMm: null,
          wallThicknessBasis: WallThicknessBasis.unknown,
          source: _riifoSource,
          productRegistryReference: 'SEC 538643 / G-022-06-1073',
        ),
      ]);

  /// All documented complementary references.
  static List<ComplementaryPipeReference> get all => _entries;

  /// Returns null when a reference is not available.
  static ComplementaryPipeReference? findById(String id) {
    for (final entry in _entries) {
      if (entry.id == id) {
        return entry;
      }
    }

    return null;
  }

  /// Returns references belonging to the selected material.
  static List<ComplementaryPipeReference> forMaterial(PipeMaterial material) {
    return List<ComplementaryPipeReference>.unmodifiable(
      _entries.where((entry) => entry.material == material),
    );
  }

  static ComplementaryPipeReference _copperK({
    required String id,
    required String designation,
    required double externalDiameterMm,
    required double wallThicknessMm,
    required String source,
  }) {
    return ComplementaryPipeReference._(
      id: id,
      brand: 'Conmetal',
      material: PipeMaterial.copper,
      series: 'Type K',
      nominalDesignation: designation,
      externalDiameterMm: externalDiameterMm,
      wallThicknessMm: wallThicknessMm,
      wallThicknessBasis: WallThicknessBasis.declared,
      source: source,
    );
  }

  static ComplementaryPipeReference _vinilitPe100(
    int diameterMm,
    double minimumWallThicknessMm,
  ) {
    return ComplementaryPipeReference._(
      id: 'vinilit-pe100-$diameterMm',
      brand: 'Vinilit',
      material: PipeMaterial.polyethylene,
      series: 'PE 100',
      nominalDesignation: '$diameterMm mm',
      externalDiameterMm: diameterMm.toDouble(),
      wallThicknessMm: minimumWallThicknessMm,
      wallThicknessBasis: WallThicknessBasis.minimum,
      source: _vinilitSource,
    );
  }
}
