import '../tables/lpg_cylinder_table.dart';

/// Result of formula f.6.
///
/// This result considers vaporization only.
/// It does not establish the total cylinder inventory.
final class LpgVaporizationResult {
  final LpgCylinderType cylinderType;
  final ConsumptionRegime regime;

  final double installedPowerKw;
  final double requestedTemperatureC;
  final int tableTemperatureC;
  final double vaporizationPerCylinderKw;

  final int requiredCylinders;

  const LpgVaporizationResult._({
    required this.cylinderType,
    required this.regime,
    required this.installedPowerKw,
    required this.requestedTemperatureC,
    required this.tableTemperatureC,
    required this.vaporizationPerCylinderKw,
    required this.requiredCylinders,
  });

  bool get usesColderReference => requestedTemperatureC != tableTemperatureC;

  /// Article 62.5 requires special attention to the
  /// vaporization capacity of Type 15 cylinders.
  bool get requiresType15CapacityReview =>
      cylinderType == LpgCylinderType.kg15 &&
      installedPowerKw > vaporizationPerCylinderKw;

  /// Maximum simultaneous discharge restriction.
  bool get exceedsType15SimultaneousLimit =>
      cylinderType == LpgCylinderType.kg15 && requiredCylinders > 2;
}

/// Criterion that determines the larger cylinder count.
enum CylinderSizingCriterion { vaporization, consumption, both }

/// Residential cylinder inventory arithmetic.
///
/// The calculated quantities do not approve cylinder
/// placement, regulators, connections or installation safety.
final class LpgCylinderResult {
  final LpgVaporizationResult vaporization;

  final double builtAreaM2;
  final DomesticConsumptionLevel consumptionLevel;
  final DomesticApplianceProfile applianceProfile;

  final int consumptionTableTemperatureC;
  final double dailyConsumptionKwh;

  final int cylindersByConsumption;
  final int operatingCylinders;
  final int reserveCylinders;
  final int totalCalculatedCylinders;

  final CylinderSizingCriterion governingCriterion;

  const LpgCylinderResult._({
    required this.vaporization,
    required this.builtAreaM2,
    required this.consumptionLevel,
    required this.applianceProfile,
    required this.consumptionTableTemperatureC,
    required this.dailyConsumptionKwh,
    required this.cylindersByConsumption,
    required this.operatingCylinders,
    required this.reserveCylinders,
    required this.totalCalculatedCylinders,
    required this.governingCriterion,
  });

  int get cylindersByVaporization => vaporization.requiredCylinders;

  bool get usesColderConsumptionReference =>
      vaporization.requestedTemperatureC != consumptionTableTemperatureC;

  /// Conservative supported scope for Type 15 groups.
  ///
  /// This is a software limitation, not a declaration
  /// that every larger inventory is prohibited.
  bool get type15OperatingGroupOutsideScope =>
      vaporization.cylinderType == LpgCylinderType.kg15 &&
      operatingCylinders > 2;

  bool get requiresAdditionalCapacityReview =>
      vaporization.requiresType15CapacityReview ||
      vaporization.exceedsType15SimultaneousLimit ||
      type15OperatingGroupOutsideScope;

  /// Only exposed when the implemented capacity
  /// checks do not identify a blocking condition.
  ///
  /// This is not an installation approval.
  int? get inventoryWithinCheckedScope =>
      requiresAdditionalCapacityReview ? null : totalCalculatedCylinders;

  String get source => LpgCylinderCalculator.regulatorySource;
}

/// LPG cylinder sizing arithmetic.
///
/// DS66/2007, Article 63:
/// - Formula f.6: vaporization.
/// - Formula f.7: domestic energy consumption.
/// - 63.3.4: larger calculated quantity.
/// - 63.3.5: equal reserve inventory.
///
/// Article 62.5: Type 15 restrictions.
///
/// No commercial consumption models or mixed cylinder
/// banks are implemented.
abstract final class LpgCylinderCalculator {
  static const int replacementPeriodDays = 20;

  // Formula f.7: propane heating value,
  // expressed dimensionally as kWh/kg.
  static const double propaneHeatingValueKwhPerKg = 13.96;

  // Numerical protection, not a regulatory limit.
  static const int maximumCalculatedCount = 1000000;

  static const String regulatorySource =
      'DS66/2007, Articles 62.5 and 63, '
      'formulas f.6 and f.7, Tables XVI-XVIII; '
      'DS20/2008, Article 1, Nos. 22 and 23';

  /// Calculates the vaporization criterion alone.
  static LpgVaporizationResult calculateVaporization({
    required double installedPowerKw,
    required LpgCylinderType cylinderType,
    required ConsumptionRegime regime,
    required double temperatureC,
  }) {
    _validatePositive(installedPowerKw, 'installedPowerKw');

    final tableTemperature = LpgCylinderTable.resolveVaporizationTemperature(
      temperatureC,
    );

    final vaporization = LpgCylinderTable.vaporizationKw(
      cylinderType: cylinderType,
      regime: regime,
      temperatureC: tableTemperature,
    )!;

    final count = _ceilCount(installedPowerKw / vaporization);

    return LpgVaporizationResult._(
      cylinderType: cylinderType,
      regime: regime,
      installedPowerKw: installedPowerKw,
      requestedTemperatureC: temperatureC,
      tableTemperatureC: tableTemperature,
      vaporizationPerCylinderKw: vaporization,
      requiredCylinders: count,
    );
  }

  /// Calculates both Article 63 criteria for a
  /// documented residential appliance profile.
  ///
  /// The caller must ensure the profile corresponds
  /// to the appliances included in installedPowerKw.
  static LpgCylinderResult calculateResidential({
    required double installedPowerKw,
    required LpgCylinderType cylinderType,
    required ConsumptionRegime regime,
    required double temperatureC,
    required double builtAreaM2,
    required DomesticApplianceProfile applianceProfile,
  }) {
    final vaporization = calculateVaporization(
      installedPowerKw: installedPowerKw,
      cylinderType: cylinderType,
      regime: regime,
      temperatureC: temperatureC,
    );

    final level = LpgCylinderTable.consumptionLevel(builtAreaM2);

    final consumptionTemperature =
        LpgCylinderTable.resolveConsumptionTemperature(temperatureC);

    final dailyConsumption = LpgCylinderTable.dailyConsumptionKwh(
      profile: applianceProfile,
      level: level,
      temperatureC: consumptionTemperature,
    );

    if (dailyConsumption == null) {
      throw UnsupportedError(
        'No documented daily consumption exists '
        'for this appliance profile and consumption level.',
      );
    }

    final consumptionCount = _ceilCount(
      dailyConsumption *
          replacementPeriodDays /
          (propaneHeatingValueKwhPerKg * cylinderType.capacityKg),
    );

    final vaporizationCount = vaporization.requiredCylinders;

    final operatingCount = vaporizationCount > consumptionCount
        ? vaporizationCount
        : consumptionCount;

    final CylinderSizingCriterion criterion;

    if (vaporizationCount > consumptionCount) {
      criterion = CylinderSizingCriterion.vaporization;
    } else if (consumptionCount > vaporizationCount) {
      criterion = CylinderSizingCriterion.consumption;
    } else {
      criterion = CylinderSizingCriterion.both;
    }

    return LpgCylinderResult._(
      vaporization: vaporization,
      builtAreaM2: builtAreaM2,
      consumptionLevel: level,
      applianceProfile: applianceProfile,
      consumptionTableTemperatureC: consumptionTemperature,
      dailyConsumptionKwh: dailyConsumption,
      cylindersByConsumption: consumptionCount,
      operatingCylinders: operatingCount,
      reserveCylinders: operatingCount,
      totalCalculatedCylinders: operatingCount * 2,
      governingCriterion: criterion,
    );
  }

  static int _ceilCount(double value) {
    if (!value.isFinite || value <= 0 || value > maximumCalculatedCount) {
      throw StateError(
        'Calculated cylinder count is outside '
        'the supported numerical range.',
      );
    }

    return value.ceil();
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
