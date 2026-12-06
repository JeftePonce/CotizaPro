import '../models/pipe_specification.dart';

/// Commercial nominal pipe sizes.
///
/// These designations must not be interpreted as
/// actual internal or external diameters.
enum PipeNominalSize {
  inch3_8('3/8"'),
  inch1_2('1/2"'),
  inch3_4('3/4"'),
  inch1('1"'),
  inch1_1_4('1 1/4"'),
  inch1_1_2('1 1/2"'),
  inch2('2"'),
  inch2_1_2('2 1/2"'),
  inch3('3"'),
  inch4('4"'),
  inch6('6"');

  const PipeNominalSize(this.label);

  final String label;
}

/// Pipe series documented in DS66, Table XI.
enum ReferencePipeSeries { copperTypeL, steelSchedule40 }

/// Regulatory pipe reference data.
///
/// Sources:
/// DS66/2007, Article 45.2.9, Tables IX and XI.
/// DS20/2008, Article 1, No. 11, replacement of Table X.
///
/// https://www.bcn.cl/leychile/navegar?idNorma=263058
/// https://www.bcn.cl/leychile/navegar?idNorma=275296
///
/// These tables do not establish the suitability of
/// a specific product or installation.
abstract final class PipeReferenceTable {
  static const String diameterSource = 'DS66/2007, Table XI';

  static const String frictionSource = 'DS66/2007, Table IX';

  static const String steelD5Source = 'DS66, Table X, replaced by DS20/2008';

  /// Internal diameters in millimeters.
  static const _copperTypeLDiameters = <PipeNominalSize, double>{
    PipeNominalSize.inch3_8: 10.92,
    PipeNominalSize.inch1_2: 13.84,
    PipeNominalSize.inch3_4: 19.94,
    PipeNominalSize.inch1: 26.04,
    PipeNominalSize.inch1_1_4: 32.12,
    PipeNominalSize.inch1_1_2: 38.24,
    PipeNominalSize.inch2: 50.42,
    PipeNominalSize.inch3: 75.25,
    PipeNominalSize.inch4: 99.20,
  };

  /// Internal diameters in millimeters.
  static const _steelSchedule40Diameters = <PipeNominalSize, double>{
    PipeNominalSize.inch1_2: 15.80,
    PipeNominalSize.inch3_4: 20.93,
    PipeNominalSize.inch1: 26.64,
    PipeNominalSize.inch1_1_4: 35.05,
    PipeNominalSize.inch1_1_2: 40.89,
    PipeNominalSize.inch2: 52.50,
    PipeNominalSize.inch3: 77.92,
    PipeNominalSize.inch4: 102.26,
    PipeNominalSize.inch6: 154.06,
  };

  /// Friction factors from Table IX.
  ///
  /// These are raw regulatory lookup values.
  /// Their applicability must be validated separately.
  static const _frictionFactors = <PipeNominalSize, double>{
    PipeNominalSize.inch3_8: 1800,
    PipeNominalSize.inch1_2: 1800,
    PipeNominalSize.inch3_4: 1800,
    PipeNominalSize.inch1: 1800,
    PipeNominalSize.inch1_1_4: 1980,
    PipeNominalSize.inch1_1_2: 1980,
    PipeNominalSize.inch2: 2160,
    PipeNominalSize.inch2_1_2: 2160,
    PipeNominalSize.inch3: 2340,
    PipeNominalSize.inch4: 2420,
  };

  /// Regulatory D^5 values for steel pipes.
  ///
  /// Values are expressed in mm^5 and follow
  /// the replacement table published in DS20/2008.
  static const _steelDiameterPower5 = <PipeNominalSize, double>{
    PipeNominalSize.inch1_2: 98.47e4,
    PipeNominalSize.inch3_4: 40.17e5,
    PipeNominalSize.inch1: 13.42e6,
    PipeNominalSize.inch1_1_4: 52.90e6,
    PipeNominalSize.inch1_1_2: 11.43e7,
    PipeNominalSize.inch2: 39.90e7,
    PipeNominalSize.inch2_1_2: 14.86e8,
    PipeNominalSize.inch3: 28.72e8,
    PipeNominalSize.inch4: 11.18e9,
  };

  /// Returns the documented internal diameter in mm.
  ///
  /// Returns null when Table XI does not provide a value.
  static double? internalDiameterMm({
    required ReferencePipeSeries series,
    required PipeNominalSize size,
  }) {
    return _diametersFor(series)[size];
  }

  /// Returns the raw friction factor from Table IX.
  ///
  /// Returns null when no value is documented.
  static double? frictionFactorK(PipeNominalSize size) {
    return _frictionFactors[size];
  }

  /// Returns the regulatory steel D^5 value in mm^5.
  ///
  /// Returns null when no value is documented.
  static double? steelDiameterPower5Mm5(PipeNominalSize size) {
    return _steelDiameterPower5[size];
  }

  /// Returns the sizes with documented internal diameters.
  ///
  /// This is not a list of approved products.
  static List<PipeNominalSize> availableSizes(ReferencePipeSeries series) {
    final diameters = _diametersFor(series);

    return List<PipeNominalSize>.unmodifiable(
      PipeNominalSize.values.where((size) => diameters.containsKey(size)),
    );
  }

  /// Creates a pipe specification from Table XI.
  ///
  /// Missing values are not estimated or interpolated.
  static PipeSpecification? getPipe({
    required ReferencePipeSeries series,
    required PipeNominalSize size,
  }) {
    final diameter = internalDiameterMm(series: series, size: size);

    if (diameter == null) {
      return null;
    }

    final material = switch (series) {
      ReferencePipeSeries.copperTypeL => PipeMaterial.copper,
      ReferencePipeSeries.steelSchedule40 => PipeMaterial.steel,
    };

    final seriesName = switch (series) {
      ReferencePipeSeries.copperTypeL => 'Type L',
      ReferencePipeSeries.steelSchedule40 => 'Schedule 40',
    };

    return PipeSpecification.fromInternalDiameter(
      material: material,
      series: seriesName,
      nominalDesignation: size.label,
      internalDiameterMm: diameter,
      source: diameterSource,
    );
  }

  static Map<PipeNominalSize, double> _diametersFor(
    ReferencePipeSeries series,
  ) {
    return switch (series) {
      ReferencePipeSeries.copperTypeL => _copperTypeLDiameters,
      ReferencePipeSeries.steelSchedule40 => _steelSchedule40Diameters,
    };
  }
}
