import 'package:flutter_test/flutter_test.dart';

import 'package:cotizapro/engines/ds66/calculators/network_topology_calculator.dart';
import 'package:cotizapro/engines/ds66/models/gas_appliance.dart';
import 'package:cotizapro/engines/ds66/models/gas_network.dart';

/// Synthetic fixtures for software verification only.
GasNetworkNode node(String id, [double? powerKw]) {
  return GasNetworkNode(
    id: id,
    appliances: [
      if (powerKw != null) GasAppliance(nominalPowerKw: powerKw, quantity: 1),
    ],
  );
}

GasNetworkSegment segment(String id, String from, String to) {
  return GasNetworkSegment(id: id, fromNodeId: from, toNodeId: to);
}

NetworkTopologyResult analyze({
  required List<GasNetworkNode> nodes,
  List<GasNetworkSegment> segments = const [],
  String supply = 'R',
}) {
  return NetworkTopologyCalculator.analyze(
    GasNetwork(supplyNodeId: supply, nodes: nodes, segments: segments),
  );
}

NetworkTopologyResult branchingNetwork() {
  return analyze(
    nodes: [node('R'), node('A'), node('B', 10), node('C', 20), node('D', 5)],
    segments: [
      segment('T1', 'R', 'A'),
      segment('T2', 'A', 'B'),
      segment('T3', 'A', 'C'),
      segment('T4', 'C', 'D'),
    ],
  );
}

void main() {
  group('NetworkTopologyCalculator', () {
    test('accumulates power in a branching network', () {
      final result = branchingNetwork();

      expect(result.totalInstalledPowerKw, 35);

      expect(result.downstreamPowerByNodeKw, {
        'R': 35.0,
        'A': 35.0,
        'B': 10.0,
        'C': 25.0,
        'D': 5.0,
      });

      expect(result.installedPowerBySegmentKw, {
        'T1': 35.0,
        'T2': 10.0,
        'T3': 25.0,
        'T4': 5.0,
      });

      expect(result.traversalOrder, ['R', 'A', 'B', 'C', 'D']);
    });

    test('returns ordered paths from the supply', () {
      final result = branchingNetwork();

      expect(result.segmentPathTo('D').map((s) => s.id).toList(), [
        'T1',
        'T3',
        'T4',
      ]);

      expect(result.segmentPathTo('B').map((s) => s.id).toList(), ['T1', 'T2']);

      expect(result.segmentPathTo('R'), isEmpty);

      expect(() => result.segmentPathTo('unknown'), throwsArgumentError);
    });

    test('supports draft nodes without appliances', () {
      final empty = analyze(nodes: [node('R')]);

      expect(empty.totalInstalledPowerKw, 0);
      expect(empty.installedPowerBySegmentKw, isEmpty);

      final draft = analyze(
        nodes: [node('R'), node('A')],
        segments: [segment('T1', 'R', 'A')],
      );

      expect(draft.totalInstalledPowerKw, 0);
      expect(draft.installedPowerBySegmentKw['T1'], 0);
    });

    test('rejects duplicate node identifiers', () {
      expect(() => analyze(nodes: [node('R'), node('R')]), throwsArgumentError);
    });

    test('rejects duplicate segment identifiers', () {
      expect(
        () => analyze(
          nodes: [node('R'), node('A'), node('B')],
          segments: [segment('T1', 'R', 'A'), segment('T1', 'R', 'B')],
        ),
        throwsArgumentError,
      );
    });

    test('rejects a missing supply node', () {
      expect(() => analyze(nodes: [node('A')]), throwsArgumentError);
    });

    test('rejects unknown segment endpoints', () {
      for (final edge in [
        segment('T1', 'unknown', 'A'),
        segment('T1', 'R', 'unknown'),
      ]) {
        expect(
          () => analyze(nodes: [node('R'), node('A')], segments: [edge]),
          throwsArgumentError,
        );
      }
    });

    test('rejects self-connections', () {
      expect(
        () => analyze(
          nodes: [node('R'), node('A')],
          segments: [segment('T1', 'R', 'A'), segment('T2', 'A', 'A')],
        ),
        throwsArgumentError,
      );
    });

    test('rejects incoming segments at the supply', () {
      expect(
        () => analyze(
          nodes: [node('R'), node('A')],
          segments: [segment('T1', 'R', 'A'), segment('T2', 'A', 'R')],
        ),
        throwsUnsupportedError,
      );
    });

    test('rejects nodes with multiple incoming segments', () {
      expect(
        () => analyze(
          nodes: [node('R'), node('A'), node('B'), node('C')],
          segments: [
            segment('T1', 'R', 'A'),
            segment('T2', 'R', 'B'),
            segment('T3', 'A', 'C'),
            segment('T4', 'B', 'C'),
          ],
        ),
        throwsUnsupportedError,
      );
    });

    test('rejects disconnected nodes', () {
      expect(
        () => analyze(
          nodes: [node('R'), node('A'), node('B')],
          segments: [segment('T1', 'R', 'A')],
        ),
        throwsUnsupportedError,
      );
    });

    test('rejects disconnected cyclic components', () {
      expect(
        () => analyze(
          nodes: [node('R'), node('A'), node('B'), node('C')],
          segments: [
            segment('T1', 'A', 'B'),
            segment('T2', 'B', 'C'),
            segment('T3', 'C', 'A'),
          ],
        ),
        throwsUnsupportedError,
      );
    });

    test('rejects appliances directly at the supply', () {
      expect(() => analyze(nodes: [node('R', 10)]), throwsUnsupportedError);
    });

    test('rejects empty or untrimmed identifiers', () {
      for (final id in ['', '   ', ' A', 'A ']) {
        expect(() => node(id), throwsArgumentError);

        expect(() => segment(id, 'R', 'A'), throwsArgumentError);

        expect(() => segment('T1', id, 'A'), throwsArgumentError);

        expect(() => segment('T1', 'R', id), throwsArgumentError);

        expect(
          () => GasNetwork(supplyNodeId: id, nodes: [], segments: []),
          throwsArgumentError,
        );
      }
    });

    test('preserves immutable inputs and results', () {
      final appliances = [GasAppliance(nominalPowerKw: 10, quantity: 1)];

      final consumptionNode = GasNetworkNode(id: 'A', appliances: appliances);

      final nodes = [node('R'), consumptionNode];

      final segments = [segment('T1', 'R', 'A')];

      final network = GasNetwork(
        supplyNodeId: 'R',
        nodes: nodes,
        segments: segments,
      );

      appliances.clear();
      nodes.clear();
      segments.clear();

      final result = NetworkTopologyCalculator.analyze(network);

      expect(result.totalInstalledPowerKw, 10);
      expect(network.nodes.length, 2);
      expect(network.segments.length, 1);

      expect(() => consumptionNode.appliances.clear(), throwsUnsupportedError);

      expect(() => network.nodes.clear(), throwsUnsupportedError);

      expect(() => network.segments.clear(), throwsUnsupportedError);

      expect(() => result.traversalOrder.clear(), throwsUnsupportedError);

      expect(
        () => result.downstreamPowerByNodeKw.clear(),
        throwsUnsupportedError,
      );

      expect(
        () => result.installedPowerBySegmentKw.clear(),
        throwsUnsupportedError,
      );

      expect(() => result.segmentPathTo('A').clear(), throwsUnsupportedError);
    });

    test('rejects accumulated numerical overflow', () {
      expect(
        () => analyze(
          nodes: [
            node('R'),
            node('A', double.maxFinite),
            node('B', double.maxFinite),
          ],
          segments: [segment('T1', 'R', 'A'), segment('T2', 'R', 'B')],
        ),
        throwsStateError,
      );
    });

    test('supports deep networks without recursion', () {
      const depth = 2000;

      final nodes = [
        node('R'),
        for (var i = 1; i <= depth; i++) node('N$i', i == depth ? 10.0 : null),
      ];

      final segments = [
        for (var i = 1; i <= depth; i++)
          segment('T$i', i == 1 ? 'R' : 'N${i - 1}', 'N$i'),
      ];

      final result = analyze(nodes: nodes, segments: segments);

      expect(result.totalInstalledPowerKw, 10);

      expect(result.traversalOrder.length, depth + 1);

      expect(result.segmentPathTo('N$depth').length, depth);

      expect(result.installedPowerBySegmentKw['T1'], 10);

      expect(result.installedPowerBySegmentKw['T$depth'], 10);
    });

    test('supports multiple appliances and quantities', () {
      final result = analyze(
        nodes: [
          node('R'),
          GasNetworkNode(
            id: 'A',
            appliances: [
              GasAppliance(nominalPowerKw: 7.5, quantity: 2),
              GasAppliance(nominalPowerKw: 12.3, quantity: 1),
            ],
          ),
        ],
        segments: [segment('T1', 'R', 'A')],
      );

      expect(result.totalInstalledPowerKw, closeTo(27.3, 1e-9));

      expect(result.installedPowerBySegmentKw['T1'], closeTo(27.3, 1e-9));
    });
  });
}
