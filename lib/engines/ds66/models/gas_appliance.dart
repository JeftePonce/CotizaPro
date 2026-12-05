/// Represents a gas appliance and its installed nominal power.
///
/// Power is expressed in kilowatts (kW).
class GasAppliance {
  final double nominalPowerKw;
  final int quantity;

  GasAppliance({required this.nominalPowerKw, required this.quantity}) {
    if (!nominalPowerKw.isFinite || nominalPowerKw <= 0) {
      throw ArgumentError.value(
        nominalPowerKw,
        'nominalPowerKw',
        'Power must be finite and positive.',
      );
    }

    if (quantity <= 0) {
      throw ArgumentError.value(
        quantity,
        'quantity',
        'Quantity must be positive.',
      );
    }
  }

  /// Total nominal power for this group of appliances.
  double get totalPowerKw => nominalPowerKw * quantity;
}
