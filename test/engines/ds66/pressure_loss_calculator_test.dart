import 'package:flutter_test/flutter_test.dart';

import 'package:cotizapro/engines/ds66/calculators/pressure_loss_calculator.dart';
import 'package:cotizapro/engines/ds66/calculators/simultaneity_calculator.dart';
import 'package:cotizapro/engines/ds66/models/gas_properties.dart';
import 'package:cotizapro/engines/ds66/models/pressure_loss_result.dart';
import 'package:cotizapro/engines/ds66/tables/gas_properties_table.dart';
import 'package:cotizapro/engines/ds66/tables/pipe_reference_table.dart';
import 'package:cotizapro/engines/ds66/tables/simultaneity_table.dart';

/// Synthetic fixture for software verification.
///
/// These inputs are not installation recommendations.
PressureLossResult calculate({
  GasProperties? gas,
  SimultaneityResult? demand,
  ReferencePipeSeries series = ReferencePipeSeries.copperTypeL,
  PipeNominalSize size = PipeNominalSize.inch1_2,
  double powerKw = 20,
  double lengthM = 10,
  double pressurePa = 2000,
}) {
  return PressureLossCalculator.calculate(
    gas:
        gas ??
        GasPropertiesTable.get(GasReference.naturalGasRegionsVAndMetropolitan),
    demand:
        demand ?? SimultaneityCalculator.fullDemand(installedPowerKw: powerKw),
    pipeSeries: series,
    nominalSize: size,
    calculationLengthM: lengthM,
    inletGaugePressurePa: pressurePa,
  );
}

void main() {
  group('PressureLossCalculator', () {
    test('uses the regulatory coefficient', () {
      expect(
        PressureLossCalculator.formulaCoefficient,
        closeTo(8.474904129251256e-8, 1e-18),
      );
    });

    test('matches independent copper calculation', () {
      final result = calculate();

      expect(result.pressureLossPa, closeTo(141.7191104057579, 1e-8));

      expect(result.diameterPower5Mm5, closeTo(507785.68161034235, 1e-6));
    });

    test('uses regulatory D5 for steel', () {
      final result = calculate(series: ReferencePipeSeries.steelSchedule40);

      expect(result.diameterPower5Mm5, 984700);

      expect(result.pressureLossPa, closeTo(73.08107553021136, 1e-8));

      expect(result.diameterPower5Source, PipeReferenceTable.steelD5Source);
    });

    test('matches independent LPG calculation', () {
      final result = calculate(gas: GasPropertiesTable.get(GasReference.lpg));

      expect(result.pressureLossPa, closeTo(47.25052489104067, 1e-8));
    });

    test('loss is proportional to calculation length', () {
      final original = calculate(lengthM: 10);
      final doubled = calculate(lengthM: 20);

      expect(
        doubled.pressureLossPa,
        closeTo(original.pressureLossPa * 2, 1e-8),
      );
    });

    test('loss is proportional to squared power', () {
      final original = calculate(powerKw: 20);
      final doubled = calculate(powerKw: 40);

      expect(
        doubled.pressureLossPa,
        closeTo(original.pressureLossPa * 4, 1e-8),
      );
    });

    test('uses demand after simultaneity', () {
      final full = calculate(powerKw: 20);

      final demand = SimultaneityCalculator.residentialMatrix(
        installedPowerKw: 20,
        installationCount: 2,
        combination: ApplianceCombination.cooker,
      );

      final reduced = calculate(demand: demand);

      expect(reduced.calculationPowerKw, closeTo(18, 1e-9));

      expect(reduced.pressureLossPa, closeTo(full.pressureLossPa * 0.81, 1e-8));

      expect(reduced.demand.factor, 0.90);
    });

    test('preserves calculation metadata', () {
      final result = calculate();

      expect(result.calculationLengthM, 10);
      expect(result.inletGaugePressurePa, 2000);
      expect(result.frictionFactorK, 1800);
      expect(result.calculationPowerKw, 20);

      expect(result.formulaSource, PressureLossCalculator.regulatorySource);

      expect(result.frictionSource, PipeReferenceTable.frictionSource);

      expect(result.usesReferenceGasProperties, isTrue);

      expect(result.exhaustsInletPressure, isFalse);
    });

    test('distinguishes supplier data from references', () {
      final gas = GasProperties(
        type: GasType.naturalGas,
        relativeDensity: 0.59,
        higherHeatingValueMjPerM3: 37.54,
        referenceTemperatureC: 15,
        referencePressureKpa: 101.3,
        origin: GasPropertiesOrigin.supplierData,
        source: 'Synthetic supplier test data',
      );

      final result = calculate(gas: gas);

      expect(result.gas, same(gas));

      expect(result.usesReferenceGasProperties, isFalse);
    });

    test('rejects invalid calculation lengths', () {
      for (final value in [
        -1.0,
        0.0,
        double.nan,
        double.infinity,
        double.negativeInfinity,
      ]) {
        expect(() => calculate(lengthM: value), throwsArgumentError);
      }
    });

    test('rejects invalid inlet pressures', () {
      for (final value in [-1.0, 0.0, double.nan, double.infinity]) {
        expect(() => calculate(pressurePa: value), throwsArgumentError);
      }
    });

    test('rejects pressures outside the method range', () {
      for (final value in [10000.0, 15000.0, 20000.0]) {
        expect(() => calculate(pressurePa: value), throwsUnsupportedError);
      }
    });

    test('rejects missing friction data', () {
      expect(
        () => calculate(
          series: ReferencePipeSeries.steelSchedule40,
          size: PipeNominalSize.inch6,
        ),
        throwsUnsupportedError,
      );
    });

    test('rejects missing documented pipe dimensions', () {
      expect(
        () => calculate(
          series: ReferencePipeSeries.steelSchedule40,
          size: PipeNominalSize.inch2_1_2,
        ),
        throwsUnsupportedError,
      );
    });

    test('flags loss exceeding available inlet pressure', () {
      final result = calculate(pressurePa: 100);

      expect(result.exhaustsInletPressure, isTrue);
    });

    test('rejects numerical overflow', () {
      expect(() => calculate(powerKw: 1e200), throwsStateError);
    });
  });
}
