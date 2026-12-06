import '../calculators/simultaneity_calculator.dart';
import 'gas_properties.dart';
import 'pipe_specification.dart';

/// Arithmetic result of a partial pressure loss calculation.
///
/// This result is experimental and does not establish
/// regulatory compliance or installation safety.
final class PressureLossResult {
  final GasProperties gas;
  final PipeSpecification pipe;
  final SimultaneityResult demand;

  final double calculationLengthM;
  final double inletGaugePressurePa;
  final double frictionFactorK;
  final double diameterPower5Mm5;
  final double pressureLossPa;

  final String formulaSource;
  final String frictionSource;
  final String diameterPower5Source;

  const PressureLossResult({
    required this.gas,
    required this.pipe,
    required this.demand,
    required this.calculationLengthM,
    required this.inletGaugePressurePa,
    required this.frictionFactorK,
    required this.diameterPower5Mm5,
    required this.pressureLossPa,
    required this.formulaSource,
    required this.frictionSource,
    required this.diameterPower5Source,
  });

  /// Power used in the pressure loss calculation.
  double get calculationPowerKw => demand.calculatedPowerKw;

  /// Indicates whether regulatory reference gas
  /// properties were used instead of supplier data.
  bool get usesReferenceGasProperties => gas.isReference;

  /// Indicates whether the arithmetic loss reaches
  /// or exceeds the available inlet gauge pressure.
  ///
  /// This is not a complete pressure validation.
  bool get exhaustsInletPressure => pressureLossPa >= inletGaugePressurePa;
}
