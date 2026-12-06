import 'gas_appliance.dart';

/// A connection or consumption point in a gas network.
final class GasNetworkNode {
  final String id;
  final List<GasAppliance> appliances;

  GasNetworkNode({
    required this.id,
    Iterable<GasAppliance> appliances = const [],
  }) : appliances = List<GasAppliance>.unmodifiable(appliances) {
    _validateId(id, 'id');
  }
}

/// A directed pipe segment connecting two nodes.
///
/// The direction follows the modeled flow from
/// the supply toward the consumption points.
///
/// Physical pipe specifications are handled separately.
final class GasNetworkSegment {
  final String id;
  final String fromNodeId;
  final String toNodeId;

  GasNetworkSegment({
    required this.id,
    required this.fromNodeId,
    required this.toNodeId,
  }) {
    _validateId(id, 'id');
    _validateId(fromNodeId, 'fromNodeId');
    _validateId(toNodeId, 'toNodeId');
  }
}

/// Immutable structural representation of a gas network.
///
/// Structural validity is checked by the topology
/// calculator, not by this data container.
final class GasNetwork {
  final String supplyNodeId;
  final List<GasNetworkNode> nodes;
  final List<GasNetworkSegment> segments;

  GasNetwork({
    required this.supplyNodeId,
    required Iterable<GasNetworkNode> nodes,
    required Iterable<GasNetworkSegment> segments,
  }) : nodes = List<GasNetworkNode>.unmodifiable(nodes),
       segments = List<GasNetworkSegment>.unmodifiable(segments) {
    _validateId(supplyNodeId, 'supplyNodeId');
  }
}

void _validateId(String value, String name) {
  if (value.trim().isEmpty || value != value.trim()) {
    throw ArgumentError.value(
      value,
      name,
      'Identifier must be non-empty and trimmed.',
    );
  }
}
