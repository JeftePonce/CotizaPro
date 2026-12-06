/// Cylinder types covered by the implemented method.
enum LpgCylinderType {
  kg15(15),
  kg45(45);

  const LpgCylinderType(this.capacityKg);

  final int capacityKg;
}

/// Gas consumption frequency.
enum ConsumptionRegime { intermittent, continuous }

/// Residential consumption levels from Table XVI.
enum DomesticConsumptionLevel { low, medium, high }

/// Appliance combinations from Table XVII.
enum DomesticApplianceProfile {
  spaceHeater,
  waterHeater,
  cooker,
  waterHeaterAndCooker,
  spaceHeaterWaterHeaterAndCooker,
  twoWaterHeatersAndCooker,
  spaceHeaterTwoWaterHeatersAndCooker,
  twoSpaceHeatersWaterHeaterAndCooker,
  twoSpaceHeatersTwoWaterHeatersAndCooker,
}

/// Regulatory LPG consumption and vaporization data.
///
/// DS66/2007, Article 63, Tables XVI, XVII and XVIII.
/// Units amended by DS20/2008, Article 1, Nos. 22 and 23.
abstract final class LpgCylinderTable {
  static const String regulatorySource =
      'DS66/2007, Article 63, Tables XVI, XVII and XVIII; '
      'DS20/2008, Article 1, Nos. 22 and 23';

  static const List<int> vaporizationTemperaturesC = [
    15,
    10,
    5,
    0,
    -5,
    -10,
    -15,
    -20,
  ];

  static const List<int> consumptionTemperaturesC = [
    10,
    5,
    0,
    -5,
    -10,
    -15,
    -20,
  ];

  // Table XVIII.
  // Column order:
  // 45 kg intermittent, 45 kg continuous,
  // 15 kg intermittent, 15 kg continuous.
  static const Map<int, List<double>> _vaporization = {
    15: [44, 38, 20, 17],
    10: [41, 35, 19, 16],
    5: [37, 31, 17, 14],
    0: [34, 28, 16, 13],
    -5: [30, 24, 15, 12],
    -10: [28, 21, 14, 10],
    -15: [23, 16, 12, 8],
    -20: [17, 10, 9, 6],
  };

  // Table XVII.
  // Energy consumption in kWh/day.
  // Temperature column order:
  // 10, 5, 0, -5, -10, -15, -20 degrees Celsius.
  //
  // Missing profile/level combinations are not inferred.
  static const Map<
    DomesticApplianceProfile,
    Map<DomesticConsumptionLevel, List<double>>
  >
  _dailyConsumption = {
    DomesticApplianceProfile.spaceHeater: {
      DomesticConsumptionLevel.low: [1.7, 3.5, 7.0, 10.5, 14.0, 17.4, 20.9],
      DomesticConsumptionLevel.medium: [
        3.5,
        10.5,
        20.9,
        31.4,
        41.9,
        52.3,
        62.8,
      ],
      DomesticConsumptionLevel.high: [3.5, 14.0, 27.9, 41.9, 55.8, 69.8, 83.7],
    },

    DomesticApplianceProfile.waterHeater: {
      DomesticConsumptionLevel.low: [2.3, 3.5, 4.6, 4.6, 4.6, 4.6, 4.6],
      DomesticConsumptionLevel.medium: [
        7.0,
        10.5,
        14.0,
        14.0,
        14.0,
        14.0,
        14.0,
      ],
      DomesticConsumptionLevel.high: [7.0, 14.0, 20.9, 20.9, 20.9, 20.9, 20.9],
    },

    DomesticApplianceProfile.cooker: {
      DomesticConsumptionLevel.low: [3.5, 4.6, 5.8, 5.8, 5.8, 5.8, 5.8],
      DomesticConsumptionLevel.medium: [4.6, 5.8, 7.0, 7.0, 7.0, 7.0, 7.0],
      DomesticConsumptionLevel.high: [7.0, 8.1, 9.3, 9.3, 9.3, 9.3, 9.3],
    },

    DomesticApplianceProfile.waterHeaterAndCooker: {
      DomesticConsumptionLevel.low: [5.8, 8.1, 10.5, 10.5, 10.5, 10.5, 10.5],
      DomesticConsumptionLevel.medium: [
        11.6,
        16.3,
        20.9,
        20.9,
        20.9,
        20.9,
        20.9,
      ],
      DomesticConsumptionLevel.high: [14.0, 25.7, 30.2, 30.2, 30.2, 30.2, 30.2],
    },

    DomesticApplianceProfile.spaceHeaterWaterHeaterAndCooker: {
      DomesticConsumptionLevel.low: [7.6, 11.6, 17.4, 20.9, 24.4, 27.9, 31.4],
      DomesticConsumptionLevel.medium: [
        15.1,
        26.7,
        41.9,
        52.3,
        62.8,
        73.3,
        83.7,
      ],
      DomesticConsumptionLevel.high: [
        17.4,
        36.0,
        58.2,
        72.1,
        86.1,
        100.0,
        114.0,
      ],
    },

    DomesticApplianceProfile.twoWaterHeatersAndCooker: {
      DomesticConsumptionLevel.medium: [
        15.1,
        21.5,
        27.9,
        27.9,
        27.9,
        27.9,
        27.9,
      ],
      DomesticConsumptionLevel.high: [17.4, 29.1, 40.7, 40.7, 40.7, 40.7, 40.7],
    },

    DomesticApplianceProfile.spaceHeaterTwoWaterHeatersAndCooker: {
      DomesticConsumptionLevel.medium: [
        18.6,
        32.0,
        48.8,
        59.3,
        69.8,
        80.2,
        90.7,
      ],
      DomesticConsumptionLevel.high: [
        20.9,
        43.0,
        68.6,
        96.1,
        96.5,
        110.5,
        124.4,
      ],
    },

    DomesticApplianceProfile.twoSpaceHeatersWaterHeaterAndCooker: {
      DomesticConsumptionLevel.medium: [
        16.9,
        32.0,
        52.3,
        68.0,
        83.7,
        99.4,
        108.2,
      ],
      DomesticConsumptionLevel.high: [
        19.2,
        43.0,
        72.1,
        93.0,
        114.0,
        134.9,
        155.8,
      ],
    },

    DomesticApplianceProfile.twoSpaceHeatersTwoWaterHeatersAndCooker: {
      DomesticConsumptionLevel.medium: [
        20.4,
        37.2,
        59.3,
        75.0,
        90.7,
        106.4,
        115.1,
      ],
      DomesticConsumptionLevel.high: [
        22.7,
        50.0,
        82.6,
        103.5,
        124.4,
        145.4,
        166.3,
      ],
    },
  };

  /// Table XVI.
  static DomesticConsumptionLevel consumptionLevel(double builtAreaM2) {
    if (!builtAreaM2.isFinite || builtAreaM2 <= 0) {
      throw ArgumentError.value(
        builtAreaM2,
        'builtAreaM2',
        'Built area must be finite and positive.',
      );
    }

    if (builtAreaM2 < 50) {
      return DomesticConsumptionLevel.low;
    }

    if (builtAreaM2 <= 75) {
      return DomesticConsumptionLevel.medium;
    }

    return DomesticConsumptionLevel.high;
  }

  /// Exact Table XVIII lookup.
  static double? vaporizationKw({
    required LpgCylinderType cylinderType,
    required ConsumptionRegime regime,
    required int temperatureC,
  }) {
    final row = _vaporization[temperatureC];

    if (row == null) {
      return null;
    }

    final offset = cylinderType == LpgCylinderType.kg45 ? 0 : 2;

    final column = regime == ConsumptionRegime.intermittent ? 0 : 1;

    return row[offset + column];
  }

  /// Exact Table XVII lookup.
  static double? dailyConsumptionKwh({
    required DomesticApplianceProfile profile,
    required DomesticConsumptionLevel level,
    required int temperatureC,
  }) {
    final column = consumptionTemperaturesC.indexOf(temperatureC);

    if (column < 0) {
      return null;
    }

    final row = _dailyConsumption[profile]?[level];

    return row?[column];
  }

  /// Explicit conservative software lookup policy.
  ///
  /// Selects the next colder documented temperature.
  /// This is not a prescribed regulatory interpolation
  /// method.
  ///
  /// No extrapolation outside -20 to 15 degrees Celsius.
  static int resolveVaporizationTemperature(double temperatureC) {
    return _resolveTemperature(temperatureC, vaporizationTemperaturesC);
  }

  /// Uses the colder documented consumption row.
  ///
  /// Between 10 and 15 degrees Celsius, Table XVII's
  /// 10-degree row is used as a conservative assumption.
  static int resolveConsumptionTemperature(double temperatureC) {
    return _resolveTemperature(temperatureC, consumptionTemperaturesC);
  }

  static int _resolveTemperature(
    double temperatureC,
    List<int> availableTemperatures,
  ) {
    if (!temperatureC.isFinite) {
      throw ArgumentError.value(
        temperatureC,
        'temperatureC',
        'Temperature must be finite.',
      );
    }

    if (temperatureC < -20 || temperatureC > 15) {
      throw UnsupportedError(
        'Temperature is outside the supported '
        'reference range.',
      );
    }

    for (final value in availableTemperatures) {
      if (value <= temperatureC) {
        return value;
      }
    }

    throw StateError('No documented temperature is available.');
  }
}
