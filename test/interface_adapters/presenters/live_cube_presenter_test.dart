import 'package:flutter_test/flutter_test.dart';

import 'package:blindsolveit/entities/cube_state.dart';
import 'package:blindsolveit/entities/move.dart';
import 'package:blindsolveit/entities/orientation.dart';
import 'package:blindsolveit/interface_adapters/presenters/cube_3d_presenter.dart';
import 'package:blindsolveit/interface_adapters/presenters/live_cube_presenter.dart';
import 'package:blindsolveit/use_cases/connection_manager.dart';
import 'package:blindsolveit/use_cases/interfaces/i_cube_connection.dart';

import '../../fixtures/fake_cube_connection.dart';
import '../../fixtures/fake_scene_3d.dart';
import '../../fixtures/move_text.dart';
import '../../fixtures/stream_helpers.dart';

// I colori attesi vengono dal modello in Python delle card #52 e #53: un cubo
// fisico con gli sticker nello spazio, visto da chi lo tiene con una faccia in
// alto e una davanti. Le mosse del cubo girano la faccia con quel centro, e il
// colore di uno sticker è quello della faccia del cubo a cui appartiene. Il
// modello non usa il codice di Orientation, di CubeState né dei presenter.

const _cube = FoundCube(id: 'cube-1', name: 'GANi4_prova');

const _start = "R U R' U' F2 L D B' R2 U";
const _startScreen = 'RBBDULUUFUDRURLBRLLFRUFRRBDDULDDFFRDUFBDLLUBFDLBFBRFBL';

/// Ogni mossa del cubo a partire da `_start`, con i colori che si vedono dopo.
const _singleMoves = <(String, String)>[
  ('U', 'UDRUUBFLBDLBURLBRLUDRUFRRBDDULDDFFRDLFRDLLUBFUFBFBRFBL'),
  ("U'", 'BLFBUURDULFRURLBRLUFBUFRRBDDULDDFFRDDLBDLLUBFUDRFBRFBL'),
  ('U2', 'FUULUDBBRUFBURLBRLDLBUFRRBDDULDDFFRDUDRDLLUBFLFRFBRFBL'),
  ('R', 'RBRDURUUDBUURRDLLRLFLUFFRBDDUFDDFFRDUFBDLLUBFFLBLBRBBL'),
  ("R'", 'RBFDUFUUDRLLDRRUUBLFBUFLRBFDURDDRFRDUFBDLLUBFDLBFBRLBL'),
  ('R2', 'RBLDUFUUDLRBLRURDULFFUFFRBDDUBDDLFRFUFBDLLUBFDLBRBRRBL'),
  ('F', 'RBBDULFLBUDRURLFRLRULBFFDRRBUUDDFFRDUFDDLUUBLDLBFBRFBL'),
  ("F'", 'RBBDULUUBLDRURLDRLRRDFFBLURBLFDDFFRDUFFDLUUBUDLBFBRFBL'),
  ('F2', 'RBBDULLUDFDRLRLBRLDBRRFURFLFUUDDFFRDUFBDLUUBUDLBFBRFBL'),
  ('D', 'RBBDULUUFUDRURLRBDLFRUFRUBFFDDRDUDFLUFBDLLFBLDLBFBRBRL'),
  ("D'", 'RBBDULUUFUDRURLFBLLFRUFRBRLLFDUDRDDFUFBDLLRBDDLBFBRUBF'),
  ('D2', 'RBBDULUUFUDRURLUBFLFRUFRFBLDRFFDDLUDUFBDLLBRLDLBFBRRBD'),
  ('L', 'LBBRULBUFUDRURLBRLRFRDFRUBDLULUDFRRDUDUBLFFLBDLFFBDFBD'),
  ("L'", 'LBBUULRUFUDRURLBRLDFRDFRFBDLULRDFBRDBLFFLBUDUDLUFBDFBR'),
  ('L2', 'DBBDULFUFUDRURLBRLLFRRFRBBDRULDDFURDFBULLDBFUDLRFBUFBL'),
  ('B', 'RLLDULUUFUDDURRBRFLFRUFRRBDDULDDFUDUBFBBLLRBFFFDBBLLRB'),
  ("B'", 'UDUDULUUFUDRURBBRBLFRUFRRBDDULDDFLLRFFBRLLDBFBRLLBBDFF'),
  ('B2', 'DRFDULUUFUDUURDBRULFRUFRRBDDULDDFBBRLFBLLLRBFLBFRBFBLD'),
];

const _burst = "U R' F2 L D' B";
const _burstScreen = 'LRURUFBUDFLRLRBLBBUBRUFURUBFRDLDRUBRFDLDLFLDUBFDLBFDDF';

/// Una mossa M del cubo arriva come R e L'.
const _sliceScreen = 'LBRUURRUDBUURRDLLRDFLDFFFBDLUFRDFBRDBLFFLBUDUFLULBDBBR';

/// Il cubo tenuto con `top` in alto e `front` davanti: i colori dello stato
/// `_start`, la mossa del cubo, la posizione in cui la scena la gira e i
/// colori dopo.
const _holds = <(Face, Face, String, String, String, String)>[
  (
    Face.down,
    Face.front,
    'DRFFDDLUDFBULLDBFUDBRRFURFLFUULUDBBRLRBLRURDULBFRBFBLD',
    'U',
    'D',
    'DRFFDDLUDFBULLDRFLDBRRFURDUBLFBUURDULRBLRUBLDLBFRBFBFU',
  ),
  (
    Face.left,
    Face.back,
    'BLFFLBUDUFDDRDUDFLBRLLBBDFFRLLDRRUUBUDRUUBFLBRULBFFDRR',
    "F'",
    "B'",
    'FUUFLBUDUFDBRDLDFFBRLLBBDFFRLLDRRLUDUDRUUBBLBLFRUFRRBD',
  ),
  (
    Face.right,
    Face.up,
    'LRBLRURDURRDFFBLURBLFBUURDUUFBDLLUBFFFDBBLLRBLFDUDRDDF',
    'L2',
    'D2',
    'LRBLRURDURRDFFBLRBBLFBUUDDFFBULLDBFUFFDBBLLURLFDUDRRDU',
  ),
];

const _far = "F D' L2 B U' R";
const _farScreen = 'BUFRUFRRRBUDBRFLDFUFDBFDBRDUDFUDLFDULBBULLRLLRRDLBBLFU';

/// Lo stato che il cubo ha dopo le mosse del cubo [notation], dal risolto.
CubeState _state(String notation) =>
    CubeState.solved.applyAll(readMoves(notation));

/// I colori attesi dopo la mossa [move] a partire da `_start`.
String _screenAfter(String move) =>
    _singleMoves.firstWhere((entry) => entry.$1 == move).$2;

void main() {
  late FakeCubeConnection connection;
  late ConnectionManager manager;
  late FakeScene3D scene;
  late Cube3DPresenter cube3D;
  late LiveCubePresenter live;

  setUp(() {
    connection = FakeCubeConnection();
    manager = ConnectionManager(connection);
    scene = FakeScene3D();
    cube3D = Cube3DPresenter(scene);
    addTearDown(manager.dispose);
  });

  /// Crea il presenter della vista dal vivo.
  void createLive() {
    live = LiveCubePresenter(manager, cube3D);
    addTearDown(live.dispose);
  }

  /// Connette il cubo e fa conoscere all'app lo stato [notation].
  Future<void> connectAndKnow(String notation) async {
    await manager.connect(_cube);
    connection.setKnownState(_state(notation));
    await settle();
  }

  group('LiveCubePresenter', () {
    group('che cosa può mostrare la vista', () {
      test("a cubo non connesso non c'è niente da seguire", () {
        createLive();

        expect(live.status, LiveCubeStatus.disconnected);
        expect(scene.calls, isEmpty);
      });

      test('a cubo connesso ma senza stato noto la scena non cambia', () async {
        createLive();

        await manager.connect(_cube);
        await settle();

        expect(live.status, LiveCubeStatus.unknownState);
        expect(scene.calls, isEmpty);
      });

      test('con lo stato noto la vista segue il cubo', () async {
        createLive();

        await connectAndKnow(_start);

        expect(live.status, LiveCubeStatus.following);
      });

      test('una disconnessione toglie il cubo da seguire', () async {
        createLive();
        await connectAndKnow(_start);

        connection.dropConnection();
        await settle();

        expect(live.status, LiveCubeStatus.disconnected);
        expect(scene.calls, ['showState']);
      });

      test("uno stato che torna sconosciuto lascia la scena com'è", () async {
        createLive();
        await connectAndKnow(_start);

        manager.setStateUnknown();
        await settle();

        expect(live.status, LiveCubeStatus.unknownState);
        expect(scene.calls, ['showState']);
        expect(scene.screen, _startScreen);
      });

      test('changes avvisa solo quando la situazione cambia', () async {
        createLive();
        final statuses = collect(live.changes);

        await manager.connect(_cube);
        await settle();
        connection.setKnownState(_state(_start));
        await settle();
        connection.setKnownState(_state('$_start R'));
        await settle();
        manager.setStateUnknown();
        await settle();

        expect(statuses, [
          LiveCubeStatus.unknownState,
          LiveCubeStatus.following,
          LiveCubeStatus.unknownState,
        ]);
      });
    });

    group('lo stato noto', () {
      test('lo stato confermato si mostra di colpo', () async {
        createLive();

        await connectAndKnow(_start);

        expect(scene.calls, ['showState']);
        expect(scene.screen, _startScreen);
      });

      test('uno stato già noto alla creazione si mostra subito', () async {
        await connectAndKnow(_start);

        createLive();

        expect(scene.calls, ['showState']);
        expect(scene.screen, _startScreen);
        expect(live.status, LiveCubeStatus.following);
      });

      test('uno stato lontano da quello mostrato si mostra di colpo', () async {
        createLive();
        await connectAndKnow(_start);

        connection.setKnownState(_state(_far));
        await settle();

        expect(scene.calls, ['showState', 'showState']);
        expect(scene.screen, _farScreen);
      });

      test('dopo uno stato sconosciuto si mostra di colpo', () async {
        createLive();
        await connectAndKnow(_start);
        manager.setStateUnknown();
        await settle();

        connection.setKnownState(_state('$_start R'));
        await settle();

        expect(scene.calls, ['showState', 'showState']);
        expect(scene.screen, _screenAfter('R'));
      });
    });

    group('le mosse del cubo', () {
      for (final (move, screen) in _singleMoves) {
        test('la mossa $move si anima', () async {
          createLive();
          await connectAndKnow(_start);

          connection.setKnownState(_state('$_start $move'));
          await settle();

          expect(scene.calls, ['showState', 'animateMove $move']);
          expect(scene.screen, screen);
        });
      }

      test("sei mosse in fretta si animano tutte, nell'ordine", () async {
        createLive();
        await connectAndKnow(_start);

        var notation = _start;
        for (final move in _burst.split(' ')) {
          notation = '$notation $move';
          connection.setKnownState(_state(notation));
        }
        await settle();

        expect(scene.calls, [
          'showState',
          for (final move in _burst.split(' ')) 'animateMove $move',
        ]);
        expect(scene.screen, _burstScreen);
      });

      test("una M arriva come R e L' e si vede come due mosse", () async {
        createLive();
        await connectAndKnow(_start);

        connection.setKnownState(_state('$_start R'));
        connection.setKnownState(_state("$_start R L'"));
        await settle();

        expect(scene.calls, ['showState', 'animateMove R', "animateMove L'"]);
        expect(scene.screen, _sliceScreen);
      });

      for (final (top, front, screen, move, position, after) in _holds) {
        test('con ${top.letter} in alto e ${front.letter} davanti', () async {
          final held = Orientation.fromTopAndFront(top: top, front: front);
          cube3D.showState(CubeState.solved, held);
          scene.calls.clear();
          createLive();

          await connectAndKnow(_start);

          expect(scene.orientation, held);
          expect(scene.screen, screen);

          connection.setKnownState(_state('$_start $move'));
          await settle();

          expect(scene.calls, ['showState', 'animateMove $position']);
          expect(scene.screen, after);
        });
      }
    });

    group('chiusura', () {
      test('dispose chiude il flusso di changes', () async {
        createLive();
        final closed = expectLater(live.changes, emitsDone);

        await live.dispose();

        await closed;
      });

      test('dopo dispose la scena non cambia più', () async {
        createLive();
        await connectAndKnow(_start);

        await live.dispose();
        connection.setKnownState(_state('$_start R'));
        await settle();

        expect(scene.calls, ['showState']);
      });
    });
  });
}
