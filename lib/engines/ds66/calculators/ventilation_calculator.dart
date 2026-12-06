import 'power_calculator.dart';
import 'room_volume_calculator.dart';

/// Ventilation communication method.
enum VentilationRoute { direct, indirect }

/// Availability of Table XXI reference values.
///
/// This status does not represent installation compliance.
enum VentilationStatus { calculated, notApplicable, incomplete }

/// Immutable Table XXI ventilation reference result.
///
/// Direct and indirect areas are reference alternatives.
/// Their applicability and distribution must be checked
/// separately according to Table XXII.
final class VentilationResult {
  final double totalInstalledPowerKw;
  final double typeAPowerKw;
  final double typeBPowerKw;

  final double? directAreaCm2;
  final double? indirectAreaCm2;

  final List<RoomAppliance> appliances;
  final VentilationStatus status;

  VentilationResult._({
    required this.totalInstalledPowerKw,
    required this.typeAPowerKw,
    required this.typeBPowerKw,
    required this.directAreaCm2,
    required this.indirectAreaCm2,
    required Iterable<RoomAppliance> appliances,
    required this.status,
  }) : appliances = List<RoomAppliance>.unmodifiable(appliances);

  /// Total nominal power of open-circuit appliances.
  double get openCircuitPowerKw => typeAPowerKw + typeBPowerKw;

  bool get hasTypeA => typeAPowerKw > 0;

  bool get hasTypeB => typeBPowerKw > 0;

  bool get hasCalculatedAreas => status == VentilationStatus.calculated;

  /// Table XXI does not establish opening distribution,
  /// permitted locations or complete ventilation safety.
  bool get requiresLayoutEvaluation => true;

  String get source => VentilationCalculator.regulatorySource;

  double? areaFor(VentilationRoute route) {
    return switch (route) {
      VentilationRoute.direct => directAreaCm2,
      VentilationRoute.indirect => indirectAreaCm2,
    };
  }

  /// Reference duct section using the selected
  /// Table XXI value and the duct length adjustment.
  ///
  /// Does not determine whether the selected route
  /// is permitted for the appliance configuration.
  double? referenceDuctSectionCm2({
    required VentilationRoute route,
    required double ductLengthM,
  }) {
    if (!ductLengthM.isFinite || ductLengthM < 0) {
      throw ArgumentError.value(
        ductLengthM,
        'ductLengthM',
        'Duct length must be finite and non-negative.',
      );
    }

    final baseArea = areaFor(route);

    if (baseArea == null) {
      return null;
    }

    final multiplier = ductLengthM > VentilationCalculator.longDuctThresholdM
        ? VentilationCalculator.longDuctMultiplier
        : 1.0;

    final result = baseArea * multiplier;

    if (!result.isFinite || result <= 0) {
      throw StateError('Calculated duct section is invalid.');
    }

    return result;
  }
}

/// Reference ventilation calculations.
///
/// DS66/2007, Article 70.2.2:
/// - Table XXI: free ventilation area.
/// - Literal c: long duct adjustment.
/// - Literal d.3: formula f.9.
///
/// This module does not evaluate the complete
/// requirements of Table XXII, opening positions,
/// combustion safety or manufacturer instructions.
abstract final class VentilationCalculator {
  static const String regulatorySource =
      'DS66/2007, Article 70.2.2, Table XXI, '
      'literal c and formula f.9';

  static const double powerThresholdKw = 25.0;

  static const double minimumDirectAreaCm2 = 100.0;

  static const double minimumIndirectAreaCm2 = 125.0;

  static const double directAreaPerKw = 4.0;

  static const double indirectAreaPerKw = 5.0;

  static const double longDuctThresholdM = 3.0;

  static const double longDuctMultiplier = 1.5;

  static const double extractorFormulaDivisor = 0.36;

  /// Calculates the reference areas from a complete
  /// appliance inventory.
  ///
  /// Type C appliances are excluded from the
  /// Table XXI power calculation.
  static VentilationResult calculate({
    required bool inventoryComplete,
    required Iterable<RoomAppliance> appliances,
  }) {
    final applianceList = List<RoomAppliance>.unmodifiable(appliances);

    final totalPower = PowerCalculator.installedPowerKw(
      applianceList.map((item) => item.appliance),
    );

    final typeAPower = PowerCalculator.installedPowerKw(
      applianceList.where((item) => item.isTypeA).map((item) => item.appliance),
    );

    final typeBPower = PowerCalculator.installedPowerKw(
      applianceList
          .where((item) => item.kind == RoomApplianceKind.typeB)
          .map((item) => item.appliance),
    );

    final openCircuitPower = typeAPower + typeBPower;

    if (!totalPower.isFinite || !openCircuitPower.isFinite) {
      throw StateError('Calculated installed power is invalid.');
    }

    final hasUnknownClassification = applianceList.any(
      (item) => item.kind == RoomApplianceKind.unknown,
    );

    double? directArea;
    double? indirectArea;

    VentilationStatus status;

    if (!inventoryComplete ||
        applianceList.isEmpty ||
        hasUnknownClassification) {
      status = VentilationStatus.incomplete;
    } else if (openCircuitPower == 0) {
      status = VentilationStatus.notApplicable;
    } else {
      if (openCircuitPower <= powerThresholdKw) {
        directArea = minimumDirectAreaCm2;
        indirectArea = minimumIndirectAreaCm2;
      } else {
        directArea = openCircuitPower * directAreaPerKw;

        indirectArea = openCircuitPower * indirectAreaPerKw;
      }

      if (!directArea.isFinite || !indirectArea.isFinite) {
        throw StateError('Calculated ventilation area is invalid.');
      }

      status = VentilationStatus.calculated;
    }

    return VentilationResult._(
      totalInstalledPowerKw: totalPower,
      typeAPowerKw: typeAPower,
      typeBPowerKw: typeBPower,
      directAreaCm2: directArea,
      indirectAreaCm2: indirectArea,
      appliances: applianceList,
      status: status,
    );
  }

  /// Calculates the geometric area remaining after
  /// subtracting grille or screen obstructions.
  ///
  /// Both areas must use square centimeters.
  static double freeAreaCm2({
    required double grossAreaCm2,
    required double obstructedAreaCm2,
  }) {
    _validateNonNegative(grossAreaCm2, 'grossAreaCm2');

    _validateNonNegative(obstructedAreaCm2, 'obstructedAreaCm2');

    if (grossAreaCm2 == 0) {
      throw ArgumentError.value(
        grossAreaCm2,
        'grossAreaCm2',
        'Gross area must be positive.',
      );
    }

    if (obstructedAreaCm2 > grossAreaCm2) {
      throw ArgumentError('Obstructed area cannot exceed gross area.');
    }

    return grossAreaCm2 - obstructedAreaCm2;
  }

  /// Additional lower ventilation area according
  /// to formula f.9, when Article 70.2.2 d.3 applies.
  ///
  /// The caller must establish applicability and
  /// provide the documented maximum extraction flow.
  ///
  /// The result is an additional area, not the
  /// complete required ventilation area.
  static double extractorAdditionalAreaCm2({
    required double maximumExtractionFlowM3h,
  }) {
    _validateNonNegative(maximumExtractionFlowM3h, 'maximumExtractionFlowM3h');

    final area = maximumExtractionFlowM3h / extractorFormulaDivisor;

    if (!area.isFinite) {
      throw StateError('Calculated additional area is invalid.');
    }

    return area;
  }

  static void _validateNonNegative(double value, String name) {
    if (!value.isFinite || value < 0) {
      throw ArgumentError.value(
        value,
        name,
        'Value must be finite and non-negative.',
      );
    }
  }
}
