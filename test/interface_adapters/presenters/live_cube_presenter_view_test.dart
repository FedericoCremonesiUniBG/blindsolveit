import 'package:flutter_test/flutter_test.dart';

import 'package:blindsolveit/entities/cube_state.dart';
import 'package:blindsolveit/entities/move.dart';
import 'package:blindsolveit/entities/orientation.dart';
import 'package:blindsolveit/entities/written_move.dart';
import 'package:blindsolveit/interface_adapters/presenters/cube_3d_presenter.dart';
import 'package:blindsolveit/interface_adapters/presenters/live_cube_presenter.dart';
import 'package:blindsolveit/use_cases/connection_manager.dart';
import 'package:blindsolveit/use_cases/interfaces/i_cube_connection.dart';

import '../../fixtures/fake_cube_connection.dart';
import '../../fixtures/fake_scene_3d.dart';
import '../../fixtures/move_text.dart';
import '../../fixtures/stream_helpers.dart';

// I colori attesi vengono dal modello in Python della card #57: un cubo fisico
// con gli sticker nello spazio, visto da chi lo tiene con il bianco in alto e
// il verde davanti. Girare la vista vuol dire far ruotare tutto il cubo nello
// spazio, attorno agli assi fissi dell'utente (x verso destra, y verso l'alto,
// z verso di lui). Il colore di uno sticker è quello della faccia del cubo a
// cui appartiene. Il modello non usa il codice di Orientation, di CubeState né
// dei presenter.

const _cube = FoundCube(id: 'cube-1', name: 'GANi4_prova');

const _start = "R U R' U' F2 L D B' R2 U";

/// I colori dello stato `_start` con la vista non girata.
const _startScreen = 'RBBDULUUFUDRURLBRLLFRUFRRBDDULDDFFRDUFBDLLUBFDLBFBRFBL';

/// I colori dello stato `_start` dopo una rotazione `x` della vista, e dopo una
/// `y`.
const _startAfterX = 'LFRUFRRBDBUURRDLLRDULDDFFRDLBFRBFBLDBLFFLBUDUFUULUDBBR';
const _startAfterY = 'UDRUUBFLBDLBFBRFBLUDRURLBRLLFDUDRDDFLFRUFRRBDUFBDLLUBF';

/// I colori del cubo risolto con la vista non girata, e dopo una rotazione `x`.
const _solvedScreen = 'UUUUUUUUURRRRRRRRRFFFFFFFFFDDDDDDDDDLLLLLLLLLBBBBBBBBB';
const _solvedAfterX = 'FFFFFFFFFRRRRRRRRRDDDDDDDDDBBBBBBBBBLLLLLLLLLUUUUUUUUU';

/// Una mossa del cubo a partire da `_start`, con la vista girata da [turns]:
/// la mossa che la scena anima ([call]) e i colori dopo ([seen]).
typedef _TurnedMove = ({String turns, String move, String call, String seen});

const _turnedMoves = <_TurnedMove>[
  (
    turns: 'x',
    move: 'R',
    call: 'animateMove R',
    seen: 'LFLUFFRBDLRBLRURDUDUFDDFFRDLBBRBLBLFBLFFLBUDUDUURUDRBR',
  ),
  (
    turns: 'x',
    move: 'U',
    call: 'animateMove B',
    seen: 'UDRUFRRBDBUDRRLLLBDULDDFFRDLBFRBFBFURLFFLBLDUBLFBUURDU',
  ),
  (
    turns: "y'",
    move: 'F',
    call: 'animateMove R',
    seen: 'BLBBULRDFRULBFFDRRUFDDLUUBLFDBRDUDFUDLBFBRFBLUDRURLFRL',
  ),
  (
    turns: 'z2',
    move: 'L',
    call: 'animateMove R',
    seen: 'DRRFDULULBLFFLBUDUDBURFDRFRFUBLURBBLLRBLRURDUDBFDBFFLD',
  ),
  (
    turns: 'z x',
    move: 'D',
    call: 'animateMove L',
    seen: 'UULBFFFRRFUULUDBBRRUUBRDDLRBFDRBLLRBFDDRDUDFLBLLFLBUDF',
  ),
];

/// Un cubo tenuto con [top] in alto e [front] davanti: i colori dello stato
/// `_start` ([start]), una mossa del cubo ([move]), la posizione in cui la
/// scena la gira ([position]) e i colori dopo ([after]). Vengono dal modello in
/// Python della card #52, come gli stessi valori del test del presenter.
typedef _HoldCase = ({
  Face top,
  Face front,
  String start,
  String move,
  String position,
  String after,
});

const _holdCases = <_HoldCase>[
  (
    top: Face.down,
    front: Face.front,
    start: 'DRFFDDLUDFBULLDBFUDBRRFURFLFUULUDBBRLRBLRURDULBFRBFBLD',
    move: 'U',
    position: 'D',
    after: 'DRFFDDLUDFBULLDRFLDBRRFURDUBLFBUURDULRBLRUBLDLBFRBFBFU',
  ),
  (
    top: Face.left,
    front: Face.back,
    start: 'BLFFLBUDUFDDRDUDFLBRLLBBDFFRLLDRRUUBUDRUUBFLBRULBFFDRR',
    move: "F'",
    position: "B'",
    after: 'FUUFLBUDUFDBRDLDFFBRLLBBDFFRLLDRRLUDUDRUUBBLBLFRUFRRBD',
  ),
  (
    top: Face.right,
    front: Face.up,
    start: 'LRBLRURDURRDFFBLURBLFBUURDUUFBDLLUBFFFDBBLLRBLFDUDRDDF',
    move: 'L2',
    position: 'D2',
    after: 'LRBLRURDURRDFFBLRBBLFBUUDDFFBULLDBFUFFDBBLLURLFDUDRRDU',
  ),
];

/// Il cubo tenuto come in [row].
Orientation _heldAs(_HoldCase row) =>
    Orientation.fromTopAndFront(top: row.top, front: row.front);

/// Lo stato che il cubo ha dopo le mosse del cubo [notation], dal risolto.
CubeState _state(String notation) =>
    CubeState.solved.applyAll(readMoves(notation));

/// Gira la vista con le rotazioni di [notation], una dopo l'altra.
void _turn(LiveCubePresenter live, String notation) {
  for (final move in WrittenMove.parseAll(notation).cast<RotationMove>()) {
    live.rotateView(move.axis, move.turn);
  }
}

void main() {
  late FakeCubeConnection connection;
  late ConnectionManager manager;
  late FakeScene3D scene;
  late LiveCubePresenter live;

  setUp(() {
    connection = FakeCubeConnection();
    manager = ConnectionManager(connection);
    scene = FakeScene3D();
    addTearDown(manager.dispose);
  });

  /// Crea il presenter della vista dal vivo.
  void createLive() {
    live = LiveCubePresenter(manager, Cube3DPresenter(scene));
    addTearDown(live.dispose);
  }

  /// Connette il cubo e fa conoscere all'app lo stato [notation].
  Future<void> connectAndKnow(String notation) async {
    await manager.connect(_cube);
    connection.setKnownState(_state(notation));
    await settle();
  }

  group('LiveCubePresenter, rotazione della vista', () {
    test("all'inizio la vista non è girata", () {
      createLive();

      expect(live.isViewTurned, isFalse);
    });

    test("a cubo non connesso gira la vista e la riporta com'era", () {
      createLive();

      live.rotateView(RotationAxis.x, Turn.clockwise);

      expect(live.isViewTurned, isTrue);
      expect(scene.screen, _solvedAfterX);

      live.resetView();

      expect(live.isViewTurned, isFalse);
      expect(scene.screen, _solvedScreen);
    });

    for (final row in _turnedMoves) {
      test('mossa ${row.move} con la vista girata da ${row.turns}', () async {
        createLive();
        await connectAndKnow(_start);
        _turn(live, row.turns);
        scene.calls.clear();

        connection.setKnownState(_state('$_start ${row.move}'));
        await settle();

        expect(scene.calls, [row.call]);
        expect(scene.screen, row.seen);
      });
    }

    test('un nuovo stato noto tiene la vista girata', () async {
      createLive();
      _turn(live, 'x');

      await connectAndKnow(_start);

      expect(live.isViewTurned, isTrue);
      expect(scene.screen, _startAfterX);
    });

    test('una disconnessione lascia la vista girata', () async {
      createLive();
      await connectAndKnow(_start);
      _turn(live, 'y');

      connection.dropConnection();
      await settle();

      expect(live.status, LiveCubeStatus.disconnected);
      expect(live.isViewTurned, isTrue);
      expect(scene.screen, _startAfterY);
    });

    test("resetView riporta la vista com'era, con lo stato noto", () async {
      createLive();
      await connectAndKnow(_start);
      _turn(live, 'y');

      live.resetView();

      expect(live.isViewTurned, isFalse);
      expect(scene.screen, _startScreen);
    });
  });

  group('LiveCubePresenter, orientamento della vista', () {
    test("all'inizio la vista è nello standard", () {
      createLive();

      expect(live.hand, Orientation.standard);
    });

    for (final row in _holdCases) {
      final held = _heldAs(row);

      test('holdAs mostra lo stato noto con $held', () async {
        createLive();
        await connectAndKnow(_start);

        live.holdAs(held);

        expect(live.hand, held);
        expect(live.isViewTurned, isFalse);
        expect(scene.orientation, held);
        expect(scene.screen, row.start);
      });

      test('una mossa del cubo gira dove la vista la mostra: $held', () async {
        createLive();
        await connectAndKnow(_start);
        live.holdAs(held);
        scene.calls.clear();

        connection.setKnownState(_state('$_start ${row.move}'));
        await settle();

        expect(scene.calls, ['animateMove ${row.position}']);
        expect(scene.screen, row.after);
      });

      test('un nuovo stato noto si mostra con $held', () async {
        createLive();
        live.holdAs(held);

        await connectAndKnow(_start);

        expect(live.hand, held);
        expect(scene.screen, row.start);
      });
    }

    test('holdAs azzera la rotazione fatta a mano', () async {
      createLive();
      await connectAndKnow(_start);
      _turn(live, 'x y');
      expect(live.isViewTurned, isTrue);
      final row = _holdCases.first;

      live.holdAs(_heldAs(row));

      expect(live.isViewTurned, isFalse);
      expect(scene.screen, row.start);
    });

    test('holdAs senza cambiare niente non tocca la scena', () async {
      createLive();
      await connectAndKnow(_start);
      scene.calls.clear();

      live.holdAs(Orientation.standard);

      expect(scene.calls, isEmpty);
      expect(scene.screen, _startScreen);
    });

    test('holdAs con la stessa orientazione gira il cubo dritto', () async {
      createLive();
      await connectAndKnow(_start);
      _turn(live, 'y');
      scene.calls.clear();

      live.holdAs(Orientation.standard);

      expect(scene.calls, ["animateRotation y'"]);
      expect(live.isViewTurned, isFalse);
      expect(scene.screen, _startScreen);
    });

    test("il ripristino porta all'orientazione, non allo standard", () async {
      createLive();
      await connectAndKnow(_start);
      final row = _holdCases.first;
      live.holdAs(_heldAs(row));
      _turn(live, 'x');
      expect(live.isViewTurned, isTrue);

      live.resetView();

      expect(live.isViewTurned, isFalse);
      expect(live.hand, _heldAs(row));
      expect(scene.screen, row.start);
    });

    test("tornando allo standard la vista è com'era", () async {
      createLive();
      await connectAndKnow(_start);
      live.holdAs(_heldAs(_holdCases.first));

      live.holdAs(Orientation.standard);

      expect(live.hand, Orientation.standard);
      expect(scene.screen, _startScreen);
    });

    test('a cubo non connesso la vista cambia orientazione lo stesso', () {
      createLive();
      final held = _heldAs(_holdCases.first);

      live.holdAs(held);

      expect(live.status, LiveCubeStatus.disconnected);
      expect(live.hand, held);
      expect(scene.orientation, held);
    });

    test("uno stato sconosciuto lascia la scena sull'ultimo stato", () async {
      createLive();
      await connectAndKnow(_start);
      manager.setStateUnknown();
      await settle();

      live.holdAs(_heldAs(_holdCases.first));

      expect(live.status, LiveCubeStatus.unknownState);
      expect(scene.screen, _holdCases.first.start);
    });
  });
}
