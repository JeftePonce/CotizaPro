import '../models/gas_properties.dart';
import 'pressure_loss_calculator.dart';

/// Experimental endpoint pressure calculation.
///
/// This result does not establish regulatory compliance
/// or validate intermediate pressures along a network.
final class PressureAvailabilityResult {
  final GasProperties gas;

  final double supplyGaugePressurePa;
  final double cumulativeFrictionLossPa;
  final double heightDifferenceM;
  final double heightPressureChangePa;

  final double netPressureDropPa;
  final double arithmeticGaugePressurePa;

  final double? referenceMaximumLossPa;
  final double? minimumAppliancePressurePa;
  final String? appliancePressureSource;

  const PressureAvailabilityResult._({
    required this.gas,
    required this.supplyGaugePressurePa,
    required this.cumulativeFrictionLossPa,
    required this.heightDifferenceM,
    required this.heightPressureChangePa,
    required this.netPressureDropPa,
    required this.arithmeticGaugePressurePa,
    required this.referenceMaximumLossPa,
    required this.minimumAppliancePressurePa,
    required this.appliancePressureSource,
  });

  /// Indicates whether the appliance is more than
  /// ten meters above the supply point.
  bool get aboveRegulatoryHeightThreshold =>
      heightDifferenceM > PressureAvailabilityCalculator.heightThresholdM;

  /// Indicates whether the arithmetic pressure is
  /// zero or negative.
  bool get pressureExhausted => arithmeticGaugePressurePa <= 0;

  /// Indicates whether the result exceeds the
  /// supported low-pressure calculation range.
  bool get outsideUpperPressureRange =>
      arithmeticGaugePressurePa >= PressureLossCalculator.upperPressureLimitPa;

  /// Returns an estimated positive endpoint pressure
  /// within the supported calculation range.
  ///
  /// This does not validate intermediate pressures.
  double? get estimatedGaugePressurePa =>
      pressureExhausted || outsideUpperPressureRange
      ? null
      : arithmeticGaugePressurePa;

  /// Diagnostic comparison against Table VIII.
  ///
  /// Friction and net pressure drop are compared
  /// separately pending professional validation.
  bool? get frictionExceedsReferenceLimit {
    final limit = referenceMaximumLossPa;

    return limit == null ? null : cumulativeFrictionLossPa > limit;
  }

  bool? get netDropExceedsReferenceLimit {
    final limit = referenceMaximumLossPa;

    return limit == null ? null : netPressureDropPa > limit;
  }

  /// Strict comparison with a documented appliance
  /// minimum operating pressure.
  ///
  /// Missing information is never treated as a pass.
  bool? get pressureAboveApplianceMinimum {
    final minimum = minimumAppliancePressurePa;
    final available = estimatedGaugePressurePa;

    if (minimum == null || available == null) {
      return null;
    }

    return available > minimum;
  }

  String get heightFormulaSource =>
      PressureAvailabilityCalculator.heightFormulaSource;

  String get pressureLimitSource =>
      PressureAvailabilityCalculator.pressureLimitSource;
}

/// Experimental pressure availability calculator.
///
/// References:
/// DS66/2007, Article 45.2.9, c.1, d and e.2.
/// DS66/2007, Table VIII.
///
/// https://www.bcn.cl/leychile/navegar?idNorma=263058
///
/// Intended for endpoint arithmetic in the supported
/// low-pressure method, without intermediate regulators.
///
/// Network-wide elevation propagation is not
/// implemented by this class.
abstract final class PressureAvailabilityCalculator {
  static const double heightCoefficient = 12.0;
  static const double heightThresholdM = 10.0;

  static const String heightFormulaSource = 'DS66/2007, Article 45.2.9, e.2';

  static const String pressureLimitSource =
      'DS66/2007, Article 45.2.9, Table VIII';

  /// Returns the Table VIII reference maximum loss.
  ///
  /// These limits refer to the supply-to-appliance
  /// paths described in the regulation.
  ///
  /// Unsupported gas categories return null.
  static double? referenceMaximumLossPa(GasType type) {
    return switch (type) {
      GasType.naturalGas => 120.0,
      GasType.lpg => 150.0,
      GasType.townGas => 120.0,
      GasType.catalyticLpg => null,
    };
  }

  /// Calculates the signed pressure contribution
  /// associated with an elevation difference.
  ///
  /// Positive height represents an upward displacement.
  /// Negative height represents a downward displacement.
  ///
  /// Signed and smaller elevation differences are
  /// supported as an experimental arithmetic extension.
  static double heightPressureChangePa({
    required GasProperties gas,
    required double heightDifferenceM,
  }) {
    if (!heightDifferenceM.isFinite) {
      throw ArgumentError.value(
        heightDifferenceM,
        'heightDifferenceM',
        'Height difference must be finite.',
      );
    }

    final result =
        heightCoefficient * (1 - gas.relativeDensity) * heightDifferenceM;

    if (!result.isFinite) {
      throw StateError('Calculated height pressure change is not finite.');
    }

    return result;
  }

  /// Estimates pressure at an appliance endpoint.
  ///
  /// Cumulative friction loss must come from a complete
  /// calculation of the same supply-to-endpoint path.
  ///
  /// The caller must establish the applicability of
  /// Table VIII and the selected calculation method.
  ///
  /// This method must not be used to recover or approve
  /// a previously blocked network branch.
  static PressureAvailabilityResult calculate({
    required GasProperties gas,
    required double supplyGaugePressurePa,
    required double cumulativeFrictionLossPa,
    required double heightDifferenceM,
    double? minimumAppliancePressurePa,
    String? appliancePressureSource,
  }) {
    _validatePositive(supplyGaugePressurePa, 'supplyGaugePressurePa');

    if (supplyGaugePressurePa >= PressureLossCalculator.upperPressureLimitPa) {
      throw UnsupportedError(
        'Supply pressure is outside the supported '
        'low-pressure method.',
      );
    }

    if (!cumulativeFrictionLossPa.isFinite || cumulativeFrictionLossPa < 0) {
      throw ArgumentError.value(
        cumulativeFrictionLossPa,
        'cumulativeFrictionLossPa',
        'Friction loss must be finite and non-negative.',
      );
    }

    if (minimumAppliancePressurePa != null) {
      _validatePositive(
        minimumAppliancePressurePa,
        'minimumAppliancePressurePa',
      );

      if (appliancePressureSource == null ||
          appliancePressureSource.trim().isEmpty) {
        throw ArgumentError(
          'Appliance pressure requirements need '
          'a documented source.',
        );
      }
    }

    final heightChange = heightPressureChangePa(
      gas: gas,
      heightDifferenceM: heightDifferenceM,
    );

    final netDrop = cumulativeFrictionLossPa - heightChange;

    final arithmeticPressure = supplyGaugePressurePa - netDrop;

    if (!netDrop.isFinite || !arithmeticPressure.isFinite) {
      throw StateError('Calculated pressure is not finite.');
    }

    return PressureAvailabilityResult._(
      gas: gas,
      supplyGaugePressurePa: supplyGaugePressurePa,
      cumulativeFrictionLossPa: cumulativeFrictionLossPa,
      heightDifferenceM: heightDifferenceM,
      heightPressureChangePa: heightChange,
      netPressureDropPa: netDrop,
      arithmeticGaugePressurePa: arithmeticPressure,
      referenceMaximumLossPa: referenceMaximumLossPa(gas.type),
      minimumAppliancePressurePa: minimumAppliancePressurePa,
      appliancePressureSource: appliancePressureSource,
    );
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
