import '../models/gas_appliance.dart';

/// Calculates the total installed nominal thermal power.
///
/// All calculations use kilowatts (kW).
///
/// This calculator does not apply simultaneity factors.
abstract final class PowerCalculator {
  static double installedPowerKw(Iterable<GasAppliance> appliances) {
    var total = 0.0;

    for (final appliance in appliances) {
      total += appliance.totalPowerKw;
    }

    if (!total.isFinite) {
      throw StateError('Calculated power is not finite.');
    }

    return total;
  }
}
