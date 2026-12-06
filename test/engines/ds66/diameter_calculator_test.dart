import 'package:flutter_test/flutter_test.dart';

import 'package:cotizapro/engines/ds66/calculators/diameter_calculator.dart';
import 'package:cotizapro/engines/ds66/models/pipe_specification.dart';

void main() {
  group('DiameterCalculator', () {
    test('calculates internal diameter', () {
      final result = DiameterCalculator.internalDiameterMm(
        externalDiameterMm: 20,
        wallThicknessMm: 2,
      );

      expect(result, 16);
    });

    test('supports decimal dimensions', () {
      final result = DiameterCalculator.internalDiameterMm(
        externalDiameterMm: 22.5,
        wallThicknessMm: 1.2,
      );

      expect(result, closeTo(20.1, 1e-9));
    });

    test('rejects invalid external diameters', () {
      for (final value in [
        0.0,
        -1.0,
        double.nan,
        double.infinity,
        double.negativeInfinity,
      ]) {
        expect(
          () => DiameterCalculator.internalDiameterMm(
            externalDiameterMm: value,
            wallThicknessMm: 1,
          ),
          throwsArgumentError,
        );
      }
    });

    test('rejects invalid wall thicknesses', () {
      for (final value in [
        0.0,
        -1.0,
        double.nan,
        double.infinity,
        double.negativeInfinity,
      ]) {
        expect(
          () => DiameterCalculator.internalDiameterMm(
            externalDiameterMm: 20,
            wallThicknessMm: value,
          ),
          throwsArgumentError,
        );
      }
    });

    test('rejects a zero internal diameter', () {
      expect(
        () => DiameterCalculator.internalDiameterMm(
          externalDiameterMm: 20,
          wallThicknessMm: 10,
        ),
        throwsArgumentError,
      );
    });

    test('rejects a negative internal diameter', () {
      expect(
        () => DiameterCalculator.internalDiameterMm(
          externalDiameterMm: 20,
          wallThicknessMm: 11,
        ),
        throwsArgumentError,
      );
    });
  });

  group('PipeSpecification', () {
    test('creates a pipe from internal diameter', () {
      final pipe = PipeSpecification.fromInternalDiameter(
        material: PipeMaterial.copper,
        series: 'Synthetic series',
        nominalDesignation: 'Test size',
        internalDiameterMm: 16,
        source: 'Synthetic test data',
      );

      expect(pipe.material, PipeMaterial.copper);
      expect(pipe.internalDiameterMm, 16);
      expect(pipe.externalDiameterMm, isNull);
      expect(pipe.wallThicknessMm, isNull);
      expect(pipe.isDiameterCalculated, isFalse);
    });

    test('creates a pipe from external dimensions', () {
      final pipe = PipeSpecification.fromDimensions(
        material: PipeMaterial.polyethylene,
        series: 'Synthetic series',
        nominalDesignation: 'Test size',
        externalDiameterMm: 20,
        wallThicknessMm: 2,
        source: 'Synthetic test data',
      );

      expect(pipe.internalDiameterMm, 16);
      expect(pipe.externalDiameterMm, 20);
      expect(pipe.wallThicknessMm, 2);
      expect(pipe.isDiameterCalculated, isTrue);
    });

    test('rejects invalid internal diameters', () {
      for (final value in [0.0, -1.0, double.nan, double.infinity]) {
        expect(
          () => PipeSpecification.fromInternalDiameter(
            material: PipeMaterial.copper,
            series: 'Synthetic series',
            nominalDesignation: 'Test size',
            internalDiameterMm: value,
            source: 'Synthetic test data',
          ),
          throwsArgumentError,
        );
      }
    });

    test('rejects an empty series', () {
      expect(
        () => PipeSpecification.fromInternalDiameter(
          material: PipeMaterial.copper,
          series: ' ',
          nominalDesignation: 'Test size',
          internalDiameterMm: 16,
          source: 'Synthetic test data',
        ),
        throwsArgumentError,
      );
    });

    test('rejects an empty nominal designation', () {
      expect(
        () => PipeSpecification.fromInternalDiameter(
          material: PipeMaterial.steel,
          series: 'Synthetic series',
          nominalDesignation: '',
          internalDiameterMm: 16,
          source: 'Synthetic test data',
        ),
        throwsArgumentError,
      );
    });

    test('requires a documented data source', () {
      expect(
        () => PipeSpecification.fromInternalDiameter(
          material: PipeMaterial.multilayer,
          series: 'Synthetic series',
          nominalDesignation: 'Test size',
          internalDiameterMm: 16,
          source: ' ',
        ),
        throwsArgumentError,
      );
    });

    test('rejects impossible external dimensions', () {
      expect(
        () => PipeSpecification.fromDimensions(
          material: PipeMaterial.polyethylene,
          series: 'Synthetic series',
          nominalDesignation: 'Test size',
          externalDiameterMm: 20,
          wallThicknessMm: 12,
          source: 'Synthetic test data',
        ),
        throwsArgumentError,
      );
    });

    test('preserves identification and source', () {
      final pipe = PipeSpecification.fromInternalDiameter(
        material: PipeMaterial.steel,
        series: 'Synthetic series',
        nominalDesignation: 'Test size',
        internalDiameterMm: 25,
        source: 'Synthetic test data',
      );

      expect(pipe.series, 'Synthetic series');
      expect(pipe.nominalDesignation, 'Test size');
      expect(pipe.source, 'Synthetic test data');
    });
  });
}
