import 'package:flutter_test/flutter_test.dart';

import 'package:cotizapro/engines/ds66/models/accessory_length.dart';
import 'package:cotizapro/engines/ds66/calculators/equivalent_length_calculator.dart';
import 'package:cotizapro/engines/ds66/calculators/pressure_loss_calculator.dart';
import 'package:cotizapro/engines/ds66/calculators/simultaneity_calculator.dart';
import 'package:cotizapro/engines/ds66/tables/gas_properties_table.dart';
import 'package:cotizapro/engines/ds66/tables/pipe_reference_table.dart';

const testSeries = ReferencePipeSeries.copperTypeL;
const testSize = PipeNominalSize.inch1_2;

/// Synthetic accessory data for software tests only.
AccessoryLength createAccessory({
  AccessoryType type = AccessoryType.other,
  String designation = 'Synthetic accessory',
  ReferencePipeSeries series = testSeries,
  PipeNominalSize size = testSize,
  int quantity = 1,
  double? equivalentLengthM = 0.5,
  String? source = 'Synthetic test data',
}) {
  return AccessoryLength(
    type: type,
    designation: designation,
    pipeSeries: series,
    nominalSize: size,
    quantity: quantity,
    unitEquivalentLengthM: equivalentLengthM,
    source: source,
  );
}

EquivalentLengthResult calculate({
  double physicalLengthM = 10,
  bool inventoryComplete = true,
  Iterable<AccessoryLength> accessories = const [],
}) {
  return EquivalentLengthCalculator.calculate(
    pipeSeries: testSeries,
    nominalSize: testSize,
    physicalLengthM: physicalLengthM,
    inventoryComplete: inventoryComplete,
    accessories: accessories,
  );
}

void main() {
  group('AccessoryLength', () {
    test('calculates accessory group length', () {
      final accessory = createAccessory(quantity: 3, equivalentLengthM: 0.5);

      expect(accessory.totalEquivalentLengthM, 1.5);
      expect(accessory.hasDocumentedLength, isTrue);
    });

    test('preserves missing equivalent length', () {
      final accessory = createAccessory(equivalentLengthM: null, source: null);

      expect(accessory.hasDocumentedLength, isFalse);
      expect(accessory.totalEquivalentLengthM, isNull);
    });

    test('rejects invalid equivalent lengths', () {
      for (final value in [
        -1.0,
        0.0,
        double.nan,
        double.infinity,
        double.negativeInfinity,
      ]) {
        expect(
          () => createAccessory(equivalentLengthM: value),
          throwsArgumentError,
        );
      }
    });

    test('rejects invalid quantities', () {
      for (final quantity in [0, -1]) {
        expect(() => createAccessory(quantity: quantity), throwsArgumentError);
      }
    });

    test('requires a source for documented length', () {
      for (final source in [null, '', '   ']) {
        expect(() => createAccessory(source: source), throwsArgumentError);
      }
    });

    test('rejects an empty accessory designation', () {
      expect(() => createAccessory(designation: ' '), throwsArgumentError);
    });
  });

  group('EquivalentLengthCalculator', () {
    test('preserves physical length without accessories', () {
      final result = calculate();

      expect(result.physicalLengthM, 10);
      expect(result.additionalLengthM, 0);
      expect(result.calculationLengthM, 10);
      expect(result.hasAccessories, isFalse);
    });

    test('adds documented accessory lengths', () {
      final result = calculate(
        accessories: [
          createAccessory(quantity: 2, equivalentLengthM: 0.5),
          createAccessory(quantity: 1, equivalentLengthM: 0.8),
          createAccessory(quantity: 1, equivalentLengthM: 0.2),
        ],
      );

      expect(result.physicalLengthM, 10);
      expect(result.additionalLengthM, closeTo(2, 1e-9));
      expect(result.calculationLengthM, closeTo(12, 1e-9));
      expect(result.hasAccessories, isTrue);
    });

    test('rejects an incomplete inventory', () {
      expect(() => calculate(inventoryComplete: false), throwsUnsupportedError);

      expect(
        () => calculate(
          inventoryComplete: false,
          accessories: [createAccessory()],
        ),
        throwsUnsupportedError,
      );
    });

    test('rejects accessories without documented length', () {
      expect(
        () => calculate(
          accessories: [createAccessory(equivalentLengthM: null, source: null)],
        ),
        throwsUnsupportedError,
      );
    });

    test('rejects incompatible pipe specifications', () {
      expect(
        () => calculate(
          accessories: [
            createAccessory(series: ReferencePipeSeries.steelSchedule40),
          ],
        ),
        throwsUnsupportedError,
      );

      expect(
        () => calculate(
          accessories: [createAccessory(size: PipeNominalSize.inch3_4)],
        ),
        throwsUnsupportedError,
      );
    });

    test('rejects invalid physical lengths', () {
      for (final value in [0.0, -1.0, double.nan, double.infinity]) {
        expect(() => calculate(physicalLengthM: value), throwsArgumentError);
      }
    });

    test('rejects numerical overflow', () {
      expect(
        () => calculate(
          accessories: [
            createAccessory(equivalentLengthM: double.maxFinite, quantity: 2),
          ],
        ),
        throwsStateError,
      );

      expect(
        () => calculate(
          physicalLengthM: double.maxFinite,
          accessories: [createAccessory(equivalentLengthM: double.maxFinite)],
        ),
        throwsStateError,
      );
    });

    test('preserves metadata in an immutable list', () {
      final accessory = createAccessory();

      final accessories = [accessory];

      final result = calculate(accessories: accessories);

      accessories.clear();

      expect(result.accessories.length, 1);
      expect(result.accessories.first, same(accessory));
      expect(result.pipeSeries, testSeries);
      expect(result.nominalSize, testSize);

      expect(result.accessories.first.source, 'Synthetic test data');

      expect(() => result.accessories.clear(), throwsUnsupportedError);
    });

    test('integrates with the pressure loss calculator', () {
      final lengthResult = calculate(
        accessories: [createAccessory(quantity: 2, equivalentLengthM: 1)],
      );

      final gas = GasPropertiesTable.get(
        GasReference.naturalGasRegionsVAndMetropolitan,
      );

      final demand = SimultaneityCalculator.fullDemand(installedPowerKw: 20);

      final original = PressureLossCalculator.calculate(
        gas: gas,
        demand: demand,
        pipeSeries: lengthResult.pipeSeries,
        nominalSize: lengthResult.nominalSize,
        calculationLengthM: lengthResult.physicalLengthM,
        inletGaugePressurePa: 2000,
      );

      final adjusted = PressureLossCalculator.calculate(
        gas: gas,
        demand: demand,
        pipeSeries: lengthResult.pipeSeries,
        nominalSize: lengthResult.nominalSize,
        calculationLengthM: lengthResult.calculationLengthM,
        inletGaugePressurePa: 2000,
      );

      expect(lengthResult.calculationLengthM, 12);

      expect(
        adjusted.pressureLossPa,
        closeTo(original.pressureLossPa * 1.2, 1e-8),
      );
    });
  });
}
