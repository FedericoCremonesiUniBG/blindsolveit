import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:blindsolveit/entities/cube_state.dart';
import 'package:blindsolveit/entities/move.dart';
import 'package:blindsolveit/frameworks_drivers/ui/flat_net_view.dart';
import 'package:blindsolveit/interface_adapters/presenters/flat_net.dart';

/// I colori dei centri di un cubo con lo schema standard.
const _colors = <Face, Color>{
  Face.up: Colors.white,
  Face.right: Colors.red,
  Face.front: Colors.green,
  Face.down: Colors.yellow,
  Face.left: Colors.orange,
  Face.back: Colors.blue,
};

Future<void> _show(WidgetTester tester, FlatNet net) {
  return tester.pumpWidget(
    MaterialApp(
      home: Scaffold(
        body: Center(child: FlatNetView(net: net)),
      ),
    ),
  );
}

/// Il colore della casella con la chiave [key], per esempio `U2`.
Color? _colorOf(WidgetTester tester, String key) {
  final sticker = tester.widget<Container>(find.byKey(ValueKey(key)));
  return (sticker.decoration! as BoxDecoration).color;
}

void main() {
  testWidgets('disegna le 54 caselle', (tester) async {
    await _show(tester, FlatNet.fromState(CubeState.solved));

    for (final face in Face.values) {
      for (var index = 0; index < 9; index++) {
        expect(find.byKey(ValueKey('${face.letter}$index')), findsOneWidget);
      }
    }
  });

  testWidgets('il cubo risolto ha i colori dei centri', (tester) async {
    await _show(tester, FlatNet.fromState(CubeState.solved));

    for (final face in Face.values) {
      for (var index = 0; index < 9; index++) {
        expect(_colorOf(tester, '${face.letter}$index'), _colors[face]);
      }
    }
  });

  testWidgets('dopo R cambiano i colori delle caselle vicine', (tester) async {
    const turn = Move(Face.right, Turn.clockwise);
    await _show(tester, FlatNet.fromState(CubeState.solved.apply(turn)));

    expect(_colorOf(tester, 'U0'), Colors.white);
    expect(_colorOf(tester, 'U2'), Colors.green);
    expect(_colorOf(tester, 'F2'), Colors.yellow);
    expect(_colorOf(tester, 'D2'), Colors.blue);
    expect(_colorOf(tester, 'B0'), Colors.white);
    expect(_colorOf(tester, 'R4'), Colors.red);
  });
}
