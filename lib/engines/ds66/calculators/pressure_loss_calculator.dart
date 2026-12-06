import 'dart:math' as math;

import '../models/gas_properties.dart';
import '../models/pressure_loss_result.dart';
import '../tables/pipe_reference_table.dart';
import 'simultaneity_calculator.dart';

/// Experimental partial pressure loss calculator.
///
/// Implements the algebraic rearrangement of formula
/// f.2 for pressures below 10 kPa.
///
/// References:
/// DS66/2007, Article 45.2.9, e.1, formula f.2.
/// DS66/2007, Article 45.2.9, f.1 and f.2.
/// DS20/2008, Article 1, No. 10 and No. 11.
///
/// https://www.bcn.cl/leychile/navegar?idNorma=263058
/// https://www.bcn.cl/leychile/navegar?idNorma=275296
///
/// This calculator does not validate an entire network.
abstract final class PressureLossCalculator {
  static const String regulatorySource =
      'DS66/2007, Article 45.2.9, e.1, formula f.2; '
      'DS20/2008, Article 1, No. 10 and No. 11';

  /// Upper exclusive gauge pressure limit for this method.
  static const double upperPressureLimitPa = 10000.0;

  /// Coefficient from regulatory formula f.2.
  ///
  /// Calculated without decimal truncation.
  static final double formulaCoefficient =
      2.68 * math.pow(10.0, -7.5).toDouble();

  /// Calculates partial pressure loss in pascals.
  ///
  /// calculationLengthM must contain the documented
  /// calculation length, including applicable equivalent
  /// lengths when required by the selected method.
  ///
  /// Automatic accessory and height calculations
  /// are not implemented in this module.
  static PressureLossResult calculate({
    required GasProperties gas,
    required SimultaneityResult demand,
    required ReferencePipeSeries pipeSeries,
    required PipeNominalSize nominalSize,
    required double calculationLengthM,
    required double inletGaugePressurePa,
  }) {
    _validatePositive(calculationLengthM, 'calculationLengthM');

    _validatePositive(inletGaugePressurePa, 'inletGaugePressurePa');

    _validatePositive(demand.calculatedPowerKw, 'calculationPowerKw');

    if (inletGaugePressurePa >= upperPressureLimitPa) {
      throw UnsupportedError(
        'Formula f.2 requires gauge pressure below '
        '10000 Pa.',
      );
    }

    final pipe = PipeReferenceTable.getPipe(
      series: pipeSeries,
      size: nominalSize,
    );

    if (pipe == null) {
      throw UnsupportedError(
        'Documented pipe dimensions are not available '
        'for ${pipeSeries.name}, ${nominalSize.label}.',
      );
    }

    final frictionFactor = PipeReferenceTable.frictionFactorK(nominalSize);

    if (frictionFactor == null) {
      throw UnsupportedError(
        'The regulatory friction factor is not available '
        'for ${nominalSize.label}.',
      );
    }

    final double diameterPower5;
    final String diameterPower5Source;

    switch (pipeSeries) {
      case ReferencePipeSeries.copperTypeL:
      case ReferencePipeSeries.copperTypeK:
        diameterPower5 = math.pow(pipe.internalDiameterMm, 5).toDouble();

        diameterPower5Source = 'D^5 calculated from ${pipe.source}';

      case ReferencePipeSeries.steelSchedule40:
        final regulatoryD5 = PipeReferenceTable.steelDiameterPower5Mm5(
          nominalSize,
        );

        if (regulatoryD5 == null) {
          throw UnsupportedError(
            'Regulatory steel D^5 is not available '
            'for ${nominalSize.label}.',
          );
        }

        diameterPower5 = regulatoryD5;

        diameterPower5Source = PipeReferenceTable.steelD5Source;
    }

    final denominator =
        formulaCoefficient * frictionFactor * gas.higherHeatingValueMjPerM3;

    final powerRatio = demand.calculatedPowerKw / denominator;

    final pressureLoss =
        math.pow(powerRatio, 2).toDouble() *
        (gas.relativeDensity * calculationLengthM / diameterPower5);

    if (!pressureLoss.isFinite || pressureLoss <= 0) {
      throw StateError('Calculated pressure loss is invalid.');
    }

    return PressureLossResult(
      gas: gas,
      pipe: pipe,
      demand: demand,
      calculationLengthM: calculationLengthM,
      inletGaugePressurePa: inletGaugePressurePa,
      frictionFactorK: frictionFactor,
      diameterPower5Mm5: diameterPower5,
      pressureLossPa: pressureLoss,
      formulaSource: regulatorySource,
      frictionSource: PipeReferenceTable.frictionSource,
      diameterPower5Source: diameterPower5Source,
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
