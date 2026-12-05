import 'package:flutter_test/flutter_test.dart';

import 'package:cotizapro/engines/ds66/calculators/unit_converter.dart';

void main() {
  group('Power conversions', () {
    test('converts watts to kilowatts', () {
      expect(
        UnitConverter.power(1000, from: PowerUnit.watt, to: PowerUnit.kilowatt),
        closeTo(1, 1e-9),
      );
    });

    test('converts megacalories per hour to kilowatts', () {
      expect(
        UnitConverter.power(
          10,
          from: PowerUnit.megacaloriePerHour,
          to: PowerUnit.kilowatt,
        ),
        closeTo(11.63, 1e-9),
      );
    });

    test('converts kilowatts to kilocalories per hour', () {
      expect(
        UnitConverter.power(
          1,
          from: PowerUnit.kilowatt,
          to: PowerUnit.kilocaloriePerHour,
        ),
        closeTo(859.845227859, 1e-6),
      );
    });

    test('preserves power after a round-trip conversion', () {
      final converted = UnitConverter.power(
        24.5,
        from: PowerUnit.kilowatt,
        to: PowerUnit.megacaloriePerHour,
      );

      final restored = UnitConverter.power(
        converted,
        from: PowerUnit.megacaloriePerHour,
        to: PowerUnit.kilowatt,
      );

      expect(restored, closeTo(24.5, 1e-9));
    });
  });

  group('Pressure conversions', () {
    test('converts millibars to pascals', () {
      expect(
        UnitConverter.pressure(
          28,
          from: PressureUnit.millibar,
          to: PressureUnit.pascal,
        ),
        closeTo(2800, 1e-9),
      );
    });

    test('converts pascals to kilopascals', () {
      expect(
        UnitConverter.pressure(
          150,
          from: PressureUnit.pascal,
          to: PressureUnit.kilopascal,
        ),
        closeTo(0.15, 1e-9),
      );
    });

    test('supports signed pressure differences', () {
      expect(
        UnitConverter.pressure(
          -120,
          from: PressureUnit.pascal,
          to: PressureUnit.millibar,
        ),
        closeTo(-1.2, 1e-9),
      );
    });
  });

  group('Length conversions', () {
    test('converts meters to millimeters', () {
      expect(
        UnitConverter.length(
          2.5,
          from: LengthUnit.meter,
          to: LengthUnit.millimeter,
        ),
        closeTo(2500, 1e-9),
      );
    });

    test('converts centimeters to meters', () {
      expect(
        UnitConverter.length(
          150,
          from: LengthUnit.centimeter,
          to: LengthUnit.meter,
        ),
        closeTo(1.5, 1e-9),
      );
    });
  });

  group('Validation', () {
    test('accepts zero and identical units', () {
      expect(
        UnitConverter.power(
          0,
          from: PowerUnit.kilowatt,
          to: PowerUnit.megacaloriePerHour,
        ),
        0,
      );

      expect(
        UnitConverter.length(
          12.5,
          from: LengthUnit.meter,
          to: LengthUnit.meter,
        ),
        12.5,
      );
    });

    test('rejects invalid input values', () {
      for (final value in [
        double.nan,
        double.infinity,
        double.negativeInfinity,
        -1.0,
      ]) {
        expect(
          () => UnitConverter.power(
            value,
            from: PowerUnit.kilowatt,
            to: PowerUnit.watt,
          ),
          throwsArgumentError,
        );

        expect(
          () => UnitConverter.length(
            value,
            from: LengthUnit.meter,
            to: LengthUnit.millimeter,
          ),
          throwsArgumentError,
        );
      }

      expect(
        () => UnitConverter.pressure(
          double.nan,
          from: PressureUnit.pascal,
          to: PressureUnit.millibar,
        ),
        throwsArgumentError,
      );
    });

    test('rejects numerical overflow', () {
      expect(
        () => UnitConverter.power(
          double.maxFinite,
          from: PowerUnit.kilowatt,
          to: PowerUnit.watt,
        ),
        throwsStateError,
      );
    });
  });
}
