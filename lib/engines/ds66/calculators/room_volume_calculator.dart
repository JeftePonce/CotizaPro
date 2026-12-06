import '../models/gas_appliance.dart';
import 'power_calculator.dart';

/// Appliance classification for room volume calculations.
///
/// Classification must come from documented appliance
/// characteristics, not from its commercial name.
enum RoomApplianceKind { typeAOther, typeAHeater, typeB, typeC, unknown }

/// Associates an existing appliance group with
/// its classification for room calculations.
final class RoomAppliance {
  final GasAppliance appliance;
  final RoomApplianceKind kind;

  const RoomAppliance({required this.appliance, required this.kind});

  bool get isTypeA =>
      kind == RoomApplianceKind.typeAOther ||
      kind == RoomApplianceKind.typeAHeater;
}

/// Applicable minimum volume calculation rule.
enum RoomVolumeRule { tableXX, formulaF8, notApplicable, undetermined }

/// Result of the implemented volume comparison.
///
/// This is not an installation approval.
enum RoomVolumeStatus { meetsMinimum, belowMinimum, notApplicable, incomplete }

/// Immutable room volume calculation result.
final class RoomVolumeResult {
  final double lengthM;
  final double widthM;
  final double actualHeightM;
  final double calculationHeightM;

  final double floorAreaM2;
  final double geometricVolumeM3;
  final double regulatoryVolumeM3;

  final double totalInstalledPowerKw;
  final double typeAPowerKw;

  final double? minimumVolumeM3;

  final List<RoomAppliance> appliances;

  final RoomVolumeRule rule;
  final RoomVolumeStatus status;

  RoomVolumeResult._({
    required this.lengthM,
    required this.widthM,
    required this.actualHeightM,
    required this.calculationHeightM,
    required this.floorAreaM2,
    required this.geometricVolumeM3,
    required this.regulatoryVolumeM3,
    required this.totalInstalledPowerKw,
    required this.typeAPowerKw,
    required this.minimumVolumeM3,
    required Iterable<RoomAppliance> appliances,
    required this.rule,
    required this.status,
  }) : appliances = List<RoomAppliance>.unmodifiable(appliances);

  bool get heightWasLimited => actualHeightM > calculationHeightM;

  /// Positive values indicate a volume surplus.
  /// Negative values indicate a volume deficit.
  double? get volumeMarginM3 {
    final minimum = minimumVolumeM3;

    return minimum == null ? null : regulatoryVolumeM3 - minimum;
  }

  double? get missingVolumeM3 {
    final margin = volumeMarginM3;

    if (margin == null) {
      return null;
    }

    return margin < 0 ? -margin : 0.0;
  }

  String get source => RoomVolumeCalculator.regulatorySource;
}

/// Rectangular room volume calculation.
///
/// DS66/2007, Article 70.2.1:
/// - Maximum calculation height: 2.4 m.
/// - Table XX: Type A appliances excluding heaters.
/// - Formula f.8: rooms containing Type A heaters.
///
/// Other installation restrictions, ventilation and
/// manufacturer requirements are not evaluated here.
abstract final class RoomVolumeCalculator {
  static const double maximumCalculationHeightM = 2.4;

  static const double typeAPowerThresholdKw = 16.0;

  static const double basicMinimumVolumeM3 = 8.0;

  static const double heaterMinimumVolumeM3 = 15.0;

  static const double heaterPowerPerVolumeKwM3 = 0.093;

  static const String regulatorySource =
      'DS66/2007, Article 70.2.1, Table XX and formula f.8';

  /// Calculates the volume and minimum volume comparison
  /// for a single rectangular room.
  ///
  /// The caller must provide the complete inventory
  /// of appliances installed in the evaluated room.
  static RoomVolumeResult calculate({
    required double lengthM,
    required double widthM,
    required double heightM,
    required bool inventoryComplete,
    required Iterable<RoomAppliance> appliances,
  }) {
    _validatePositive(lengthM, 'lengthM');
    _validatePositive(widthM, 'widthM');
    _validatePositive(heightM, 'heightM');

    final applianceList = List<RoomAppliance>.unmodifiable(appliances);

    final calculationHeight = heightM > maximumCalculationHeightM
        ? maximumCalculationHeightM
        : heightM;

    final area = lengthM * widthM;

    final geometricVolume = area * heightM;

    final regulatoryVolume = area * calculationHeight;

    for (final value in [area, geometricVolume, regulatoryVolume]) {
      if (!value.isFinite || value <= 0) {
        throw StateError('Calculated room geometry is invalid.');
      }
    }

    final totalPower = PowerCalculator.installedPowerKw(
      applianceList.map((item) => item.appliance),
    );

    final typeAPower = PowerCalculator.installedPowerKw(
      applianceList.where((item) => item.isTypeA).map((item) => item.appliance),
    );

    final hasHeater = applianceList.any(
      (item) => item.kind == RoomApplianceKind.typeAHeater,
    );

    final hasUnknownClassification = applianceList.any(
      (item) => item.kind == RoomApplianceKind.unknown,
    );

    double? minimum;
    RoomVolumeRule rule;
    RoomVolumeStatus status;

    if (!inventoryComplete ||
        applianceList.isEmpty ||
        hasUnknownClassification) {
      rule = RoomVolumeRule.undetermined;
      status = RoomVolumeStatus.incomplete;
    } else if (typeAPower == 0) {
      // Article 70.2.1 does not provide a minimum
      // volume formula for Type B or C alone.
      rule = RoomVolumeRule.notApplicable;
      status = RoomVolumeStatus.notApplicable;
    } else {
      if (hasHeater) {
        rule = RoomVolumeRule.formulaF8;

        final calculatedMinimum = typeAPower / heaterPowerPerVolumeKwM3;

        minimum = calculatedMinimum > heaterMinimumVolumeM3
            ? calculatedMinimum
            : heaterMinimumVolumeM3;
      } else {
        rule = RoomVolumeRule.tableXX;

        minimum = typeAPower <= typeAPowerThresholdKw
            ? basicMinimumVolumeM3
            : typeAPower - basicMinimumVolumeM3;
      }

      if (!minimum.isFinite || minimum <= 0) {
        throw StateError('Calculated minimum volume is invalid.');
      }

      status = regulatoryVolume >= minimum
          ? RoomVolumeStatus.meetsMinimum
          : RoomVolumeStatus.belowMinimum;
    }

    return RoomVolumeResult._(
      lengthM: lengthM,
      widthM: widthM,
      actualHeightM: heightM,
      calculationHeightM: calculationHeight,
      floorAreaM2: area,
      geometricVolumeM3: geometricVolume,
      regulatoryVolumeM3: regulatoryVolume,
      totalInstalledPowerKw: totalPower,
      typeAPowerKw: typeAPower,
      minimumVolumeM3: minimum,
      appliances: applianceList,
      rule: rule,
      status: status,
    );
  }

  static void _validatePositive(double value, String name) {
    if (!value.isFinite || value <= 0) {
      throw ArgumentError.value(
        value,
        name,
        'Dimension must be finite and positive.',
      );
    }
  }
}
