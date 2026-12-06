import 'room_volume_calculator.dart';
import 'ventilation_calculator.dart';

/// Combined status of the implemented room calculations.
///
/// This status does not represent regulatory approval
/// or complete installation compliance.
enum RoomTechnicalStatus {
  referenceResultsAvailable,
  volumeBelowMinimum,
  incomplete,
}

/// Installation aspects not evaluated by this module.
enum PendingRoomCheck {
  installationLocation,
  ventilationLayout,
  manufacturerRequirements,
  combustionAndExhaust,
}

/// Consolidated technical result for a single room.
///
/// Preserves the original calculation results,
/// documentary sources and evaluation limitations.
final class RoomTechnicalResult {
  final String roomId;
  final bool inventoryComplete;

  final RoomVolumeResult volume;
  final VentilationResult ventilation;

  final RoomTechnicalStatus status;

  const RoomTechnicalResult._({
    required this.roomId,
    required this.inventoryComplete,
    required this.volume,
    required this.ventilation,
    required this.status,
  });

  /// Immutable appliance inventory.
  List<RoomAppliance> get appliances => volume.appliances;

  double get totalInstalledPowerKw => volume.totalInstalledPowerKw;

  bool get hasVolumeDeficit => volume.status == RoomVolumeStatus.belowMinimum;

  bool get hasIncompleteInformation => status == RoomTechnicalStatus.incomplete;

  bool get hasVentilationReference => ventilation.hasCalculatedAreas;

  /// Sources used by the component calculators.
  List<String> get sources =>
      List<String>.unmodifiable([volume.source, ventilation.source]);

  /// Checks outside the scope of this evaluator.
  ///
  /// Their individual applicability depends on
  /// the actual installation.
  List<PendingRoomCheck> get pendingChecks => const [
    PendingRoomCheck.installationLocation,
    PendingRoomCheck.ventilationLayout,
    PendingRoomCheck.manufacturerRequirements,
    PendingRoomCheck.combustionAndExhaust,
  ];

  /// This partial evaluation cannot approve an
  /// actual gas installation.
  bool get canIssueInstallationApproval => false;
}

/// Coordinates the existing room volume and
/// ventilation calculators.
///
/// No regulatory formulas are duplicated here.
abstract final class RoomTechnicalEvaluator {
  static const String version = '1.0.0';

  static RoomTechnicalResult evaluate({
    required String roomId,
    required double lengthM,
    required double widthM,
    required double heightM,
    required bool inventoryComplete,
    required Iterable<RoomAppliance> appliances,
  }) {
    final normalizedRoomId = roomId.trim();

    if (normalizedRoomId.isEmpty) {
      throw ArgumentError.value(
        roomId,
        'roomId',
        'Room identifier cannot be empty.',
      );
    }

    // Capture the input once so both calculators
    // receive exactly the same appliance inventory.
    final snapshot = List<RoomAppliance>.unmodifiable(appliances);

    final volume = RoomVolumeCalculator.calculate(
      lengthM: lengthM,
      widthM: widthM,
      heightM: heightM,
      inventoryComplete: inventoryComplete,
      appliances: snapshot,
    );

    final ventilation = VentilationCalculator.calculate(
      inventoryComplete: inventoryComplete,
      appliances: snapshot,
    );

    final RoomTechnicalStatus status;

    if (volume.status == RoomVolumeStatus.incomplete ||
        ventilation.status == VentilationStatus.incomplete) {
      status = RoomTechnicalStatus.incomplete;
    } else if (volume.status == RoomVolumeStatus.belowMinimum) {
      status = RoomTechnicalStatus.volumeBelowMinimum;
    } else {
      status = RoomTechnicalStatus.referenceResultsAvailable;
    }

    return RoomTechnicalResult._(
      roomId: normalizedRoomId,
      inventoryComplete: inventoryComplete,
      volume: volume,
      ventilation: ventilation,
      status: status,
    );
  }
}
