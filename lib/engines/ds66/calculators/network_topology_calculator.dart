import '../models/gas_network.dart';
import 'power_calculator.dart';

/// Structural analysis of a single-supply gas network.
///
/// All power values represent installed nominal power.
/// No simultaneity or pressure calculation is applied.
final class NetworkTopologyResult {
  final GasNetwork network;

  final List<String> traversalOrder;

  final Map<String, double> downstreamPowerByNodeKw;
  final Map<String, double> installedPowerBySegmentKw;

  final Map<String, GasNetworkSegment> _incomingSegmentByNode;

  NetworkTopologyResult._({
    required this.network,
    required List<String> traversalOrder,
    required Map<String, double> downstreamPowerByNodeKw,
    required Map<String, double> installedPowerBySegmentKw,
    required Map<String, GasNetworkSegment> incomingSegmentByNode,
  }) : traversalOrder = List<String>.unmodifiable(traversalOrder),
       downstreamPowerByNodeKw = Map<String, double>.unmodifiable(
         downstreamPowerByNodeKw,
       ),
       installedPowerBySegmentKw = Map<String, double>.unmodifiable(
         installedPowerBySegmentKw,
       ),
       _incomingSegmentByNode = Map<String, GasNetworkSegment>.unmodifiable(
         incomingSegmentByNode,
       );

  /// Total installed power of the entire network.
  double get totalInstalledPowerKw =>
      downstreamPowerByNodeKw[network.supplyNodeId]!;

  /// Returns the ordered path from the supply to a node.
  ///
  /// The supply node has an empty path.
  ///
  /// Complexity: O(h), where h is the node depth.
  List<GasNetworkSegment> segmentPathTo(String nodeId) {
    if (!downstreamPowerByNodeKw.containsKey(nodeId)) {
      throw ArgumentError.value(
        nodeId,
        'nodeId',
        'Node does not exist in the network.',
      );
    }

    final reversedPath = <GasNetworkSegment>[];
    var currentId = nodeId;

    while (currentId != network.supplyNodeId) {
      final segment = _incomingSegmentByNode[currentId]!;

      reversedPath.add(segment);
      currentId = segment.fromNodeId;
    }

    return List<GasNetworkSegment>.unmodifiable(reversedPath.reversed);
  }
}

/// Validates and analyzes rooted directed trees.
///
/// Supported scope:
/// - One supply node.
/// - One incoming segment per non-supply node.
/// - All nodes reachable from the supply.
/// - No cycles or self-connections.
///
/// This is a structural and arithmetic analysis.
/// It does not establish hydraulic or regulatory
/// suitability of a gas installation.
abstract final class NetworkTopologyCalculator {
  static NetworkTopologyResult analyze(GasNetwork network) {
    final nodesById = <String, GasNetworkNode>{};

    for (final node in network.nodes) {
      if (nodesById.containsKey(node.id)) {
        throw ArgumentError('Duplicate node identifier: ${node.id}.');
      }

      nodesById[node.id] = node;
    }

    final supply = nodesById[network.supplyNodeId];

    if (supply == null) {
      throw ArgumentError('The supply node does not exist.');
    }

    if (supply.appliances.isNotEmpty) {
      throw UnsupportedError(
        'The supply node cannot contain appliances '
        'in the supported network model.',
      );
    }

    final outgoingSegments = <String, List<GasNetworkSegment>>{
      for (final id in nodesById.keys) id: <GasNetworkSegment>[],
    };

    final incomingSegments = <String, GasNetworkSegment>{};

    final segmentIds = <String>{};

    for (final segment in network.segments) {
      if (!segmentIds.add(segment.id)) {
        throw ArgumentError('Duplicate segment identifier: ${segment.id}.');
      }

      if (!nodesById.containsKey(segment.fromNodeId) ||
          !nodesById.containsKey(segment.toNodeId)) {
        throw ArgumentError(
          'Segment ${segment.id} references '
          'an unknown node.',
        );
      }

      if (segment.fromNodeId == segment.toNodeId) {
        throw ArgumentError('Self-connection in segment ${segment.id}.');
      }

      if (segment.toNodeId == network.supplyNodeId) {
        throw UnsupportedError(
          'The supply node cannot have incoming segments.',
        );
      }

      if (incomingSegments.containsKey(segment.toNodeId)) {
        throw UnsupportedError(
          'Node ${segment.toNodeId} has multiple '
          'incoming segments.',
        );
      }

      incomingSegments[segment.toNodeId] = segment;

      outgoingSegments[segment.fromNodeId]!.add(segment);
    }

    // Breadth-first traversal without recursion.
    final traversalOrder = <String>[network.supplyNodeId];

    final visited = <String>{network.supplyNodeId};

    for (var index = 0; index < traversalOrder.length; index++) {
      final nodeId = traversalOrder[index];

      for (final segment in outgoingSegments[nodeId]!) {
        final childId = segment.toNodeId;

        if (!visited.add(childId)) {
          throw UnsupportedError(
            'A cycle or repeated connection was detected.',
          );
        }

        traversalOrder.add(childId);
      }
    }

    if (visited.length != nodesById.length) {
      final unreachable = nodesById.keys
          .where((id) => !visited.contains(id))
          .join(', ');

      throw UnsupportedError(
        'Nodes unreachable from the supply: '
        '$unreachable. The network may contain '
        'disconnected components or cycles.',
      );
    }

    final nodePowers = <String, double>{};
    final segmentPowers = <String, double>{};

    // Reverse traversal ensures that child powers
    // are available before their parent is evaluated.
    for (final nodeId in traversalOrder.reversed) {
      final node = nodesById[nodeId]!;

      var totalPower = PowerCalculator.installedPowerKw(node.appliances);

      for (final segment in outgoingSegments[nodeId]!) {
        final childPower = nodePowers[segment.toNodeId]!;

        segmentPowers[segment.id] = childPower;
        totalPower += childPower;

        if (!totalPower.isFinite) {
          throw StateError(
            'Accumulated power is not finite '
            'at node $nodeId.',
          );
        }
      }

      nodePowers[nodeId] = totalPower;
    }

    return NetworkTopologyResult._(
      network: network,
      traversalOrder: traversalOrder,
      downstreamPowerByNodeKw: nodePowers,
      installedPowerBySegmentKw: segmentPowers,
      incomingSegmentByNode: incomingSegments,
    );
  }
}
