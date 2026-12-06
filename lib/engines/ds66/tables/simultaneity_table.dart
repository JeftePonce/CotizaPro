/// Appliance configurations defined in DS66, Table VII.
///
/// Each configuration refers to the appliances connected
/// to the individual residential installations.
enum ApplianceCombination {
  cooker,
  waterHeaterAndCooker,
  waterHeaterCookerAndSpaceHeater,
  other,
}

/// A documented interval from the regulatory table.
final class SimultaneityRange {
  final int minInstallations;
  final int maxInstallations;

  final double cooker;
  final double waterHeaterAndCooker;
  final double waterHeaterCookerAndSpaceHeater;
  final double other;

  const SimultaneityRange(
    this.minInstallations,
    this.maxInstallations,
    this.cooker,
    this.waterHeaterAndCooker,
    this.waterHeaterCookerAndSpaceHeater,
    this.other,
  );

  bool contains(int installationCount) {
    return installationCount >= minInstallations &&
        installationCount <= maxInstallations;
  }

  double factorFor(ApplianceCombination combination) {
    return switch (combination) {
      ApplianceCombination.cooker => cooker,
      ApplianceCombination.waterHeaterAndCooker => waterHeaterAndCooker,
      ApplianceCombination.waterHeaterCookerAndSpaceHeater =>
        waterHeaterCookerAndSpaceHeater,
      ApplianceCombination.other => other,
    };
  }
}

/// Regulatory simultaneity factors.
///
/// Source:
/// DS66/2007, Article 45.2.9, b.4, Table VII.
///
/// https://www.bcn.cl/leychile/navegar?idNorma=263058
/// https://nuevo.leychile.cl/Navegar/imagen/JPG/34821.jpg
///
/// This table provides reference values.
/// Applicability must be checked by the calculator.
abstract final class SimultaneityTable {
  static const String regulatorySource =
      'DS66/2007, Article 45.2.9, b.4, Table VII';

  static const int minInstallations = 1;
  static const int maxInstallations = 200;

  static const List<SimultaneityRange> _ranges = [
    SimultaneityRange(1, 1, 1.00, 1.00, 1.00, 1.00),
    SimultaneityRange(2, 2, 0.90, 0.82, 0.84, 0.93),
    SimultaneityRange(3, 3, 0.73, 0.63, 0.67, 0.76),
    SimultaneityRange(4, 4, 0.64, 0.54, 0.59, 0.66),
    SimultaneityRange(5, 5, 0.58, 0.48, 0.54, 0.61),
    SimultaneityRange(6, 6, 0.54, 0.43, 0.49, 0.57),
    SimultaneityRange(7, 7, 0.50, 0.40, 0.46, 0.54),
    SimultaneityRange(8, 8, 0.48, 0.38, 0.45, 0.51),
    SimultaneityRange(9, 9, 0.46, 0.36, 0.43, 0.49),
    SimultaneityRange(10, 10, 0.44, 0.34, 0.41, 0.48),
    SimultaneityRange(11, 15, 0.40, 0.31, 0.38, 0.44),
    SimultaneityRange(16, 20, 0.36, 0.27, 0.35, 0.40),
    SimultaneityRange(21, 30, 0.32, 0.24, 0.32, 0.38),
    SimultaneityRange(31, 44, 0.28, 0.21, 0.29, 0.35),
    SimultaneityRange(45, 58, 0.26, 0.19, 0.28, 0.32),
    SimultaneityRange(59, 72, 0.24, 0.18, 0.27, 0.31),
    SimultaneityRange(73, 86, 0.23, 0.17, 0.26, 0.30),
    SimultaneityRange(87, 100, 0.22, 0.16, 0.25, 0.29),
    SimultaneityRange(101, 133, 0.20, 0.15, 0.24, 0.28),
    SimultaneityRange(134, 166, 0.19, 0.14, 0.23, 0.27),
    SimultaneityRange(167, 200, 0.18, 0.13, 0.22, 0.26),
  ];

  /// Returns the documented regulatory range.
  ///
  /// Returns null when the installation count is
  /// outside the documented table.
  static SimultaneityRange? rangeFor(int installationCount) {
    for (final range in _ranges) {
      if (range.contains(installationCount)) {
        return range;
      }
    }

    return null;
  }

  /// Returns the documented simultaneity factor.
  ///
  /// Missing values are never interpolated,
  /// extrapolated or replaced with zero.
  static double? factorFor({
    required int installationCount,
    required ApplianceCombination combination,
  }) {
    return rangeFor(installationCount)?.factorFor(combination);
  }
}
