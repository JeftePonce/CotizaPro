import 'lpg_cylinder_table.dart';

/// Historical weather station reference.
///
/// Values are derived from official DMC records.
/// They do not establish applicability to an entire
/// municipality or climatic zone.
final class DesignTemperatureReference {
  final int stationCode;
  final String locality;
  final String stationName;

  final int coldestMonth;
  final double historicalMinimumC;

  final int recordStartYear;
  final int recordEndYear;

  const DesignTemperatureReference._({
    required this.stationCode,
    required this.locality,
    required this.stationName,
    required this.coldestMonth,
    required this.historicalMinimumC,
    required this.recordStartYear,
    required this.recordEndYear,
  });

  /// Reference calculation based on Article 63.3.3.
  ///
  /// Applicability of the selected station to the
  /// installation site must be established separately.
  double get referenceTemperatureC =>
      historicalMinimumC + DesignTemperatureCatalog.temperatureAdjustmentC;

  /// Temperature row used by the vaporization table.
  int get vaporizationTableTemperatureC =>
      LpgCylinderTable.resolveVaporizationTemperature(referenceTemperatureC);

  /// Temperature row used by the daily consumption table.
  int get consumptionTableTemperatureC =>
      LpgCylinderTable.resolveConsumptionTemperature(referenceTemperatureC);

  String get historicalSource =>
      'https://climatologia.meteochile.gob.cl/'
      'application/historico/'
      'temperaturaHistoricaAnual/$stationCode';

  String get climatologicalNormalSource =>
      'https://climatologia.meteochile.gob.cl/'
      'application/historico/'
      'datosNormales/$stationCode';

  String get regulatorySource => DesignTemperatureCatalog.regulatorySource;
}

/// Offline reference catalog for LPG cylinder calculations.
///
/// Data source: Dirección Meteorológica de Chile.
///
/// The coldest month is identified using the monthly
/// mean temperature normals for 1991-2020.
///
/// Where months share the lowest normal, the colder
/// historical absolute minimum is selected.
///
/// No automatic municipality-to-station mapping
/// or climatic zone equivalence is inferred.
abstract final class DesignTemperatureCatalog {
  static const String version = '1.0.0';

  static const String reviewedOn = '2026-12-06';

  static const int normalStartYear = 1991;
  static const int normalEndYear = 2020;

  static const double temperatureAdjustmentC = 5.0;

  static const String regulatorySource = 'DS66/2007, Article 63.3.3';

  static const String dataSource = 'Dirección Meteorológica de Chile (DMC)';

  static const List<DesignTemperatureReference> all = [
    DesignTemperatureReference._(
      stationCode: 360019,
      locality: 'Concepción',
      stationName: 'Carriel Sur',
      coldestMonth: 7,
      historicalMinimumC: -3.8,
      recordStartYear: 1966,
      recordEndYear: 2026,
    ),
    DesignTemperatureReference._(
      stationCode: 200006,
      locality: 'Iquique',
      stationName: 'Diego Aracena',
      coldestMonth: 8,
      historicalMinimumC: 7.6,
      recordStartYear: 1981,
      recordEndYear: 2026,
    ),
    DesignTemperatureReference._(
      stationCode: 520006,
      locality: 'Punta Arenas',
      stationName: 'Carlos Ibáñez',
      coldestMonth: 7,
      historicalMinimumC: -18.7,
      recordStartYear: 1964,
      recordEndYear: 2026,
    ),
    DesignTemperatureReference._(
      stationCode: 330020,
      locality: 'Santiago',
      stationName: 'Quinta Normal',
      coldestMonth: 7,
      historicalMinimumC: -4.6,
      recordStartYear: 1914,
      recordEndYear: 2026,
    ),
    DesignTemperatureReference._(
      stationCode: 390006,
      locality: 'Valdivia',
      stationName: 'Pichoy',
      coldestMonth: 7,
      historicalMinimumC: -7.2,
      recordStartYear: 1966,
      recordEndYear: 2026,
    ),
  ];

  /// Finds a reference by its official DMC station code.
  static DesignTemperatureReference? findByStationCode(int stationCode) {
    for (final reference in all) {
      if (reference.stationCode == stationCode) {
        return reference;
      }
    }

    return null;
  }

  /// Searches catalog labels, not geographical coverage.
  ///
  /// Unknown localities return an empty list.
  static List<DesignTemperatureReference> search(String query) {
    final normalizedQuery = _normalize(query);

    if (normalizedQuery.isEmpty) {
      return all;
    }

    return List<DesignTemperatureReference>.unmodifiable(
      all.where(
        (reference) =>
            _normalize(reference.locality).contains(normalizedQuery) ||
            _normalize(reference.stationName).contains(normalizedQuery) ||
            reference.stationCode.toString().contains(normalizedQuery),
      ),
    );
  }

  static String _normalize(String value) {
    return value
        .trim()
        .toLowerCase()
        .replaceAll('á', 'a')
        .replaceAll('é', 'e')
        .replaceAll('í', 'i')
        .replaceAll('ó', 'o')
        .replaceAll('ú', 'u')
        .replaceAll('ü', 'u');
  }
}
