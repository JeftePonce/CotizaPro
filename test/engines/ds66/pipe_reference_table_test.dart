import 'package:flutter_test/flutter_test.dart';

import 'package:cotizapro/engines/ds66/models/pipe_specification.dart';
import 'package:cotizapro/engines/ds66/tables/pipe_reference_table.dart';

void main() {
  group('PipeReferenceTable', () {
    // Expected values transcribed from the official
    // Tables IX, X (DS20/2008) and XI.
    const expectedRows = [
      (
        size: PipeNominalSize.inch3_8,
        copper: 10.92,
        steel: null,
        friction: 1800.0,
        steelD5: null,
      ),
      (
        size: PipeNominalSize.inch1_2,
        copper: 13.84,
        steel: 15.80,
        friction: 1800.0,
        steelD5: 984700.0,
      ),
      (
        size: PipeNominalSize.inch3_4,
        copper: 19.94,
        steel: 20.93,
        friction: 1800.0,
        steelD5: 4017000.0,
      ),
      (
        size: PipeNominalSize.inch1,
        copper: 26.04,
        steel: 26.64,
        friction: 1800.0,
        steelD5: 13420000.0,
      ),
      (
        size: PipeNominalSize.inch1_1_4,
        copper: 32.12,
        steel: 35.05,
        friction: 1980.0,
        steelD5: 52900000.0,
      ),
      (
        size: PipeNominalSize.inch1_1_2,
        copper: 38.24,
        steel: 40.89,
        friction: 1980.0,
        steelD5: 114300000.0,
      ),
      (
        size: PipeNominalSize.inch2,
        copper: 50.42,
        steel: 52.50,
        friction: 2160.0,
        steelD5: 399000000.0,
      ),
      (
        size: PipeNominalSize.inch2_1_2,
        copper: null,
        steel: null,
        friction: 2160.0,
        steelD5: 1486000000.0,
      ),
      (
        size: PipeNominalSize.inch3,
        copper: 75.25,
        steel: 77.92,
        friction: 2340.0,
        steelD5: 2872000000.0,
      ),
      (
        size: PipeNominalSize.inch4,
        copper: 99.20,
        steel: 102.26,
        friction: 2420.0,
        steelD5: 11180000000.0,
      ),
      (
        size: PipeNominalSize.inch6,
        copper: null,
        steel: 154.06,
        friction: null,
        steelD5: null,
      ),
    ];

    for (final row in expectedRows) {
      test('matches regulatory data for ${row.size.label}', () {
        expect(
          PipeReferenceTable.internalDiameterMm(
            series: ReferencePipeSeries.copperTypeL,
            size: row.size,
          ),
          row.copper,
        );

        expect(
          PipeReferenceTable.internalDiameterMm(
            series: ReferencePipeSeries.steelSchedule40,
            size: row.size,
          ),
          row.steel,
        );

        expect(PipeReferenceTable.frictionFactorK(row.size), row.friction);

        final d5 = PipeReferenceTable.steelDiameterPower5Mm5(row.size);

        final expectedD5 = row.steelD5;

        if (expectedD5 == null) {
          expect(d5, isNull);
        } else {
          expect(d5, closeTo(expectedD5, 1e-5));
        }

        expect(
          PipeReferenceTable.getPipe(
            series: ReferencePipeSeries.copperTypeL,
            size: row.size,
          )?.internalDiameterMm,
          row.copper,
        );

        expect(
          PipeReferenceTable.getPipe(
            series: ReferencePipeSeries.steelSchedule40,
            size: row.size,
          )?.internalDiameterMm,
          row.steel,
        );
      });
    }

    test('creates a copper pipe with documented metadata', () {
      final pipe = PipeReferenceTable.getPipe(
        series: ReferencePipeSeries.copperTypeL,
        size: PipeNominalSize.inch1_2,
      )!;

      expect(pipe.material, PipeMaterial.copper);
      expect(pipe.series, 'Type L');
      expect(pipe.nominalDesignation, '1/2"');
      expect(pipe.internalDiameterMm, 13.84);
      expect(pipe.externalDiameterMm, isNull);
      expect(pipe.wallThicknessMm, isNull);
      expect(pipe.isDiameterCalculated, isFalse);
      expect(pipe.source, 'DS66/2007, Table XI');
    });

    test('creates a steel pipe with documented metadata', () {
      final pipe = PipeReferenceTable.getPipe(
        series: ReferencePipeSeries.steelSchedule40,
        size: PipeNominalSize.inch1,
      )!;

      expect(pipe.material, PipeMaterial.steel);
      expect(pipe.series, 'Schedule 40');
      expect(pipe.nominalDesignation, '1"');
      expect(pipe.internalDiameterMm, 26.64);
      expect(pipe.externalDiameterMm, isNull);
      expect(pipe.wallThicknessMm, isNull);
      expect(pipe.isDiameterCalculated, isFalse);
      expect(pipe.source, 'DS66/2007, Table XI');
    });

    test('returns only documented sizes in an immutable list', () {
      final copperSizes = PipeReferenceTable.availableSizes(
        ReferencePipeSeries.copperTypeL,
      );

      final steelSizes = PipeReferenceTable.availableSizes(
        ReferencePipeSeries.steelSchedule40,
      );

      expect(copperSizes.length, 9);
      expect(steelSizes.length, 9);

      expect(copperSizes, isNot(contains(PipeNominalSize.inch6)));

      expect(steelSizes, contains(PipeNominalSize.inch6));

      expect(steelSizes, isNot(contains(PipeNominalSize.inch3_8)));

      expect(copperSizes, isNot(contains(PipeNominalSize.inch2_1_2)));

      expect(steelSizes, isNot(contains(PipeNominalSize.inch2_1_2)));

      expect(
        () => copperSizes.add(PipeNominalSize.inch6),
        throwsUnsupportedError,
      );

      expect(() => steelSizes.clear(), throwsUnsupportedError);
    });
  });
}
