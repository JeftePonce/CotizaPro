import '../models/pipe_specification.dart';
import 'complementary_pipe_catalog.dart';

/// Commercial nominal pipe sizes.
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

/// Pipe series supported by the experimental engine.
///
/// Copper Type K uses manufacturer dimensional data
/// pending professional and normative verification.
enum ReferencePipeSeries { copperTypeL, steelSchedule40, copperTypeK }

/// Pipe dimensions and calculation references.
///
/// Regulatory tables and manufacturer dimensions
/// retain their respective documentary sources.
abstract final class PipeReferenceTable {
  static const String diameterSource = 'DS66/2007, Table XI';

  static const String frictionSource = 'DS66/2007, Table IX';

  static const String steelD5Source = 'DS66, Table X, replaced by DS20/2008';

  static const Map<PipeNominalSize, double> _copperLDiameters = {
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

  static const Map<PipeNominalSize, double> _steelDiameters = {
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

  static const Map<PipeNominalSize, double> _frictionFactors = {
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

  static const Map<PipeNominalSize, double> _steelDiameterPower5 = {
    PipeNominalSize.inch1_2: 98.47e4,
    PipeNominalSize.inch3_4: 401.7e4,
    PipeNominalSize.inch1: 1342e4,
    PipeNominalSize.inch1_1_4: 5290e4,
    PipeNominalSize.inch1_1_2: 11430e4,
    PipeNominalSize.inch2: 39900e4,
    PipeNominalSize.inch2_1_2: 148600e4,
    PipeNominalSize.inch3: 287200e4,
    PipeNominalSize.inch4: 1118000e4,
  };

  static double? internalDiameterMm({
    required ReferencePipeSeries series,
    required PipeNominalSize size,
  }) {
    return switch (series) {
      ReferencePipeSeries.copperTypeL => _copperLDiameters[size],

      ReferencePipeSeries.steelSchedule40 => _steelDiameters[size],

      ReferencePipeSeries.copperTypeK => _copperKPipe(size)?.internalDiameterMm,
    };
  }

  static double? frictionFactorK(PipeNominalSize size) {
    return _frictionFactors[size];
  }

  static double? steelDiameterPower5Mm5(PipeNominalSize size) {
    return _steelDiameterPower5[size];
  }

  /// Returns sizes with documented dimensional data.
  ///
  /// Availability of dimensions alone does not
  /// guarantee that every calculation parameter exists.
  static List<PipeNominalSize> availableSizes(ReferencePipeSeries series) {
    return List<PipeNominalSize>.unmodifiable(
      PipeNominalSize.values.where(
        (size) => internalDiameterMm(series: series, size: size) != null,
      ),
    );
  }

  static PipeSpecification? getPipe({
    required ReferencePipeSeries series,
    required PipeNominalSize size,
  }) {
    if (series == ReferencePipeSeries.copperTypeK) {
      return _copperKPipe(size);
    }

    final diameter = internalDiameterMm(series: series, size: size);

    if (diameter == null) {
      return null;
    }

    final isCopper = series == ReferencePipeSeries.copperTypeL;

    return PipeSpecification.fromInternalDiameter(
      material: isCopper ? PipeMaterial.copper : PipeMaterial.steel,
      series: isCopper ? 'Type L' : 'Schedule 40',
      nominalDesignation: size.label,
      internalDiameterMm: diameter,
      source: diameterSource,
    );
  }

  /// Resolves Type K dimensions from the existing
  /// manufacturer catalog without duplicating data.
  ///
  /// The resulting geometry is experimental and
  /// must be reviewed against the applicable standard.
  static PipeSpecification? _copperKPipe(PipeNominalSize size) {
    for (final reference in ComplementaryPipeCatalog.forMaterial(
      PipeMaterial.copper,
    )) {
      if (reference.series == 'Type K' &&
          reference.nominalDesignation == size.label &&
          reference.supportsHydraulicCalculation) {
        return reference.declaredGeometry;
      }
    }

    return null;
  }
}
