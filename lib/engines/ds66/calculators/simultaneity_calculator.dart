import '../tables/simultaneity_table.dart';

/// Supported demand calculation methods.
enum DemandCalculationMethod { fullDemand, residentialMatrix }

/// Result of a nominal power demand calculation.
///
/// This result does not certify the installation
/// or establish the suitability of a pipe diameter.
final class SimultaneityResult {
  final double installedPowerKw;
  final double factor;
  final double calculatedPowerKw;

  final DemandCalculationMethod method;
  final int? installationCount;
  final ApplianceCombination? combination;
  final String source;

  const SimultaneityResult._({
    required this.installedPowerKw,
    required this.factor,
    required this.calculatedPowerKw,
    required this.method,
    required this.installationCount,
    required this.combination,
    required this.source,
  });

  bool get hasReduction => factor < 1.0;
}

/// Calculates gas power demand.
///
/// Source:
/// DS66/2007, Article 45.2.9, b.2, b.3 and b.4.
///
/// This implementation does not support custom
/// industrial or commercial simultaneity factors.
abstract final class SimultaneityCalculator {
  static const String fullDemandSource = 'DS66/2007, Article 45.2.9, b.2';

  /// Calculates demand without applying any reduction.
  ///
  /// Suitable as the arithmetic base calculation
  /// when simultaneity is not applied.
  static SimultaneityResult fullDemand({required double installedPowerKw}) {
    _validatePower(installedPowerKw);

    return SimultaneityResult._(
      installedPowerKw: installedPowerKw,
      factor: 1.0,
      calculatedPowerKw: installedPowerKw,
      method: DemandCalculationMethod.fullDemand,
      installationCount: null,
      combination: null,
      source: fullDemandSource,
    );
  }

  /// Calculates demand for a residential interior matrix.
  ///
  /// The installation count must represent residential
  /// installations, not individual appliances.
  ///
  /// The caller must establish that Table VII applies
  /// and that the selected appliance combination
  /// correctly represents the installations.
  ///
  /// Mixed configurations requiring separate assessment
  /// are not resolved automatically by this method.
  static SimultaneityResult residentialMatrix({
    required double installedPowerKw,
    required int installationCount,
    required ApplianceCombination combination,
  }) {
    _validatePower(installedPowerKw);

    if (installationCount < 2) {
      throw ArgumentError.value(
        installationCount,
        'installationCount',
        'A residential matrix must supply more '
            'than one residential installation.',
      );
    }

    final factor = SimultaneityTable.factorFor(
      installationCount: installationCount,
      combination: combination,
    );

    if (factor == null) {
      throw UnsupportedError(
        'Installation count is outside the '
        'documented range of Table VII.',
      );
    }

    final calculatedPowerKw = installedPowerKw * factor;

    if (!calculatedPowerKw.isFinite || calculatedPowerKw <= 0) {
      throw StateError('Calculated demand is invalid.');
    }

    return SimultaneityResult._(
      installedPowerKw: installedPowerKw,
      factor: factor,
      calculatedPowerKw: calculatedPowerKw,
      method: DemandCalculationMethod.residentialMatrix,
      installationCount: installationCount,
      combination: combination,
      source: SimultaneityTable.regulatorySource,
    );
  }

  static void _validatePower(double powerKw) {
    if (!powerKw.isFinite || powerKw <= 0) {
      throw ArgumentError.value(
        powerKw,
        'installedPowerKw',
        'Installed power must be finite and positive.',
      );
    }
  }
}
