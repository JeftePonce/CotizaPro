import '../models/gas_properties.dart';

/// Gas reference configurations from DS66, Table VI,
/// as replaced by DS20 of 2008.
///
/// Regional names correspond to the original regulation.
enum GasReference {
  townGasMetropolitan,
  townGasRegionVIII,
  catalyticLpg,
  lpg,
  naturalGasRegionsVAndMetropolitan,
  naturalGasRegionVIII,
  naturalGasRegionXII,
}

/// Regulatory reference values.
///
/// These values are not a substitute for the actual
/// properties of the gas being supplied.
///
/// Source:
/// DS20/2008, Article 1, paragraphs 8, 9 and 10.
/// https://www.bcn.cl/leychile/navegar?idNorma=275296
abstract final class GasPropertiesTable {
  static const String regulatorySource = 'DS66, Table VI, amended by DS20/2008';

  static GasProperties get(GasReference reference) {
    return switch (reference) {
      GasReference.townGasMetropolitan => _reference(
        type: GasType.townGas,
        density: 0.86,
        pcs: 18.84,
        pressureKpa: 95.6,
      ),
      GasReference.townGasRegionVIII => _reference(
        type: GasType.townGas,
        density: 0.93,
        pcs: 21.78,
      ),
      GasReference.catalyticLpg => _reference(
        type: GasType.catalyticLpg,
        density: 1.60,
        pcs: 95.04,
      ),
      GasReference.lpg => _reference(
        type: GasType.lpg,
        density: 2.00,
        pcs: 119.70,
      ),
      GasReference.naturalGasRegionsVAndMetropolitan => _reference(
        type: GasType.naturalGas,
        density: 0.59,
        pcs: 37.54,
      ),
      GasReference.naturalGasRegionVIII => _reference(
        type: GasType.naturalGas,
        density: 0.59,
        pcs: 40.56,
      ),
      GasReference.naturalGasRegionXII => _reference(
        type: GasType.naturalGas,
        density: 0.59,
        pcs: 39.73,
      ),
    };
  }

  static GasProperties _reference({
    required GasType type,
    required double density,
    required double pcs,
    double pressureKpa = 101.3,
  }) {
    return GasProperties(
      type: type,
      relativeDensity: density,
      higherHeatingValueMjPerM3: pcs,
      referenceTemperatureC: 15.0,
      referencePressureKpa: pressureKpa,
      origin: GasPropertiesOrigin.regulatoryReference,
      source: regulatorySource,
    );
  }
}
