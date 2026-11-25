import 'package:flutter_test/flutter_test.dart';

import 'package:blindsolveit/entities/cube_state.dart';
import 'package:blindsolveit/entities/move.dart';
import 'package:blindsolveit/entities/orientation.dart';
import 'package:blindsolveit/entities/written_move.dart';
import 'package:blindsolveit/interface_adapters/presenters/cube_3d_presenter.dart';

import '../../fixtures/fake_scene_3d.dart';
import '../../fixtures/move_text.dart';

// I valori attesi vengono da un modello in Python della card #57: un cubo
// fisico con gli sticker nello spazio, visto da chi lo tiene con una faccia in
// alto e una davanti. Girare la vista vuol dire far ruotare tutto il cubo nello
// spazio, attorno agli assi fissi dell'utente (x verso destra, y verso l'alto,
// z verso di lui), dopo le mosse già fatte. Il colore di uno sticker è quello
// della faccia del cubo a cui appartiene. Il modello non usa le tabelle di
// Orientation né il codice dei presenter.

/// Un caso di sole rotazioni della vista: il cubo ha lo stato dello
/// [scramble] (mosse del cubo, dal risolto) ed è tenuto con [top] in alto e
/// [front] davanti. [turns] sono le rotazioni della vista, una dopo l'altra, e
/// [seen] ha, per ognuna, i 54 colori che l'utente vede dopo averla fatta,
/// nell'ordine di Kociemba (facce U, R, F, D, L, B dell'utente, nove caselle
/// ciascuna), ognuno scritto con la lettera della faccia del cubo a cui
/// appartiene il centro di quel colore.
typedef _ViewCase = ({
  Face top,
  Face front,
  String scramble,
  String turns,
  List<String> seen,
});

/// Un caso con le mosse del cubo: la vista gira con [turns], poi il cubo
/// comunica [moves] (nel riferimento del cubo). [calls] sono le animazioni che
/// la scena riceve, [seen] i colori alla fine e [plain] gli stessi colori con
/// la vista non girata.
typedef _LiveCase = ({
  Face top,
  Face front,
  String turns,
  String moves,
  List<String> calls,
  String seen,
  String plain,
});

/// Un caso con le mosse scritte: l'utente fa [moves] dal cubo risolto, tenuto
/// con [top] in alto e [front] davanti, e gira la vista con [turns]. [seen]
/// sono i colori alla fine e [plain] gli stessi colori con la vista non girata.
/// Il risultato è lo stesso se la vista si gira prima o dopo le mosse.
typedef _WrittenViewCase = ({
  Face top,
  Face front,
  String moves,
  String turns,
  String seen,
  String plain,
});

const _singleScramble = "R U R' U'";

/// Il cubo di `_singleScramble`, tenuto standard, dopo ogni rotazione della
/// vista da sola.
const _singleTurns = <(String, String)>[
  ('x', 'FFDFFUFFFUBRRRRRRUDDRDDDDDDBBBBBBRRBLLLLLLBLLFUUFUULUU'),
  ("x'", 'BBBBBBRRBURRRRRRBUUULUUFUUFFFDFFUFFFLLBLLLLLLDDDDDDRDD'),
  ('x2', 'DDRDDDDDDRRURRBURRBBBBBBRRBUULUUFUUFLLLLLLLLBFFFUFFDFF'),
  ('y', 'UUUUUUFFLBRRBBBBBBRRUBRRURRRDDDDDDDDFFDFFUFFFBLLLLLLLL'),
  ("y'", 'LFFUUUUUUFFDFFUFFFBLLLLLLLLDDDDDDDDRBRRBBBBBBRRUBRRURR'),
  ('y2', 'FUUFUULUUBLLLLLLLLBRRBBBBBBDDDDDDRDDRRUBRRURRFFDFFUFFF'),
  ('z', 'LLBLLLLLLUUUUUUFFLFFFFFFFUDUBRRRRRRUDDDDDDDDRRBBRBBBBB'),
  ("z'", 'URRRRRRBURDDDDDDDDDUFFFFFFFLLLLLLBLLLFFUUUUUUBBBBBRBBR'),
  ('z2', 'DDDDDDRDDLLLLLLLLBFFFUFFDFFFUUFUULUURRURRBURRBBBBBBRRB'),
];

const _viewCases = <_ViewCase>[
  (
    top: Face.up,
    front: Face.front,
    scramble: "R U R' U'",
    turns: 'x y',
    seen: [
      'FFDFFUFFFUBRRRRRRUDDRDDDDDDBBBBBBRRBLLLLLLBLLFUUFUULUU',
      'FFFFFFFUDFUUFUULUUUBRRRRRRUBBBBBRBBRDDRDDDDDDLLLLLLBLL',
    ],
  ),
  (
    top: Face.up,
    front: Face.front,
    scramble: "R U R' U'",
    turns: 'y x',
    seen: [
      'UUUUUUFFLBRRBBBBBBRRUBRRURRRDDDDDDDDFFDFFUFFFBLLLLLLLL',
      'RRUBRRURRBBBBBRBBRRDDDDDDDDLLLLLLLLBDUFFFFFFFLFFUUUUUU',
    ],
  ),
  (
    top: Face.down,
    front: Face.front,
    scramble: "F R U' B2",
    turns: "z' x2 y",
    seen: [
      'RRRLLBDDBUUBUUDLLDFFLFFLDDDRRFRRFLLLFDRFDRFBBUUUBBUBBU',
      'RRFRRFLLLDLLDUUBUUUBBUBBUUURRRLLBDDBBBFRDFRDFDDDLFFLFF',
      'LRRLRRLFFDDDLFFLFFDLLDUUBUURBBRLDRLDUBBUBBUUUBBFRDFRDF',
    ],
  ),
  (
    top: Face.left,
    front: Face.up,
    scramble: "R2 D' F U2 B",
    turns: "y' z x' y2",
    seen: [
      'LLBFLRUURDDUUURUUBRRFBFBBFBDULBRLDDDUDFLDRFDRRFFFBBLLL',
      'FLUDDDRRFUFLULLRRBBBRFFRBBFUUDUUDBRUDBDDRUDLLFBLFBLRFL',
      'LFRLBFLBFLLBFLRUURFLUDDDRRFBBRFFRBBFDDDLRBLUDURBDUUDUU',
      'FBLFBLRFLDDDLRBLUDURBDUUDUUFBBRFFRBBLLBFLRUURFLUDDDRRF',
    ],
  ),
  (
    top: Face.back,
    front: Face.left,
    scramble: "L2 D' F B2 R U' L'",
    turns: "z2 x' y' z y x",
    seen: [
      'DDDLFFBDUBRFBDFDULDFRDLRLLLUUBUBBUUUFDRLURFFFLBRLRBBRR',
      'RRBBRLRBLFFLRDUBBDDDDLFFBDUDFRDLRLLLFLFFUDFRRUUUBBUBUU',
      'BLLRRBRBRDDDLFFBDUFLFFUDFRRLDDLLFLRRUUUBBUBUUFFLRDUBBD',
      'BBUUBUUUURRBBRLRBLFFFRULRDFBLDDFDUFDLLLRLDRFDLUDFDBFRB',
      'UUBUBBUUULUDFDBFRBRRBBRLRBLDDDLFFBDUFFFRULRDFLLLRLDRFD',
      'RRBBRLRBLFFLRDUBBDDDDLFFBDUDFRDLRLLLFLFFUDFRRUUUBBUBUU',
    ],
  ),
];

const _liveCases = <_LiveCase>[
  (
    top: Face.up,
    front: Face.front,
    turns: 'x',
    moves: "R U R' U'",
    calls: [
      'animateMove R',
      'animateMove B',
      "animateMove R'",
      "animateMove B'",
    ],
    seen: 'FFDFFUFFFUBRRRRRRUDDRDDDDDDBBBBBBRRBLLLLLLBLLFUUFUULUU',
    plain: 'UULUUFUUFRRUBRRURRFFDFFUFFFDDRDDDDDDBLLLLLLLLBRRBBBBBB',
  ),
  (
    top: Face.up,
    front: Face.front,
    turns: "y'",
    moves: "F2 B' L D",
    calls: [
      'animateMove R2',
      "animateMove L'",
      'animateMove F',
      'animateMove D',
    ],
    seen: 'LUDLUDBBBLFFUFFRRRDDDLLLBBURRFDDFUUFBBRBBDLRULRULRUDFF',
    plain: 'BLLBUUBDDLRULRUDFFLFFUFFRRRFFFRDURDUDDDLLLBBUBBRBBDLRU',
  ),
  (
    top: Face.down,
    front: Face.front,
    turns: 'z x2',
    moves: "R2 D' F U2 B",
    calls: [
      'animateMove D2',
      "animateMove R'",
      'animateMove B',
      'animateMove L2',
      'animateMove F',
    ],
    seen: 'RUURLFBLLUDFLDRFDRRFFFBBLLLDDDLRBLUDDDUUURUUBRRFBFBBFB',
    plain: 'FLUDDDRRFUFLULLRRBBBRFFRBBFUUDUUDBRUDBDDRUDLLFBLFBLRFL',
  ),
  (
    top: Face.left,
    front: Face.up,
    turns: "x' y",
    moves: "U R' F2 L D' B",
    calls: [
      'animateMove D',
      "animateMove R'",
      'animateMove B2',
      'animateMove L',
      "animateMove U'",
      'animateMove F',
    ],
    seen: 'UFFUDDLLRUBDURLURLDDBLBBDDBRRLBUBLDDRRBFLUFLBRRFFFUFFU',
    plain: 'RRBFLUFLBDLDDBDBBBLBRDURDBLLRULRUDBUFUURFFRFFLUULDFRDF',
  ),
  (
    top: Face.back,
    front: Face.left,
    turns: "z' y2",
    moves: "L2 D' F B2 R",
    calls: [
      'animateMove B2',
      "animateMove D'",
      'animateMove L',
      'animateMove R2',
      'animateMove F',
    ],
    seen: 'FDULUUFFBLLLUBBUBBUUDBRRLLBFFLRDUBDURBRRFDRFDFLDRLDRFD',
    plain: 'UULBBLBBLUUBDUFFLFRRFFLLDDDRRRFFBDDRLUUFDDFRBDRBURLUBL',
  ),
];

const _writtenViewCases = <_WrittenViewCase>[
  (
    top: Face.up,
    front: Face.front,
    moves: "R U R' U'",
    turns: 'y',
    seen: 'UUUUUUFFLBRRBBBBBBRRUBRRURRRDDDDDDDDFFDFFUFFFBLLLLLLLL',
    plain: 'UULUUFUUFRRUBRRURRFFDFFUFFFDDRDDDDDDBLLLLLLLLBRRBBBBBB',
  ),
  (
    top: Face.up,
    front: Face.front,
    moves: "Uw R U R' U' Uw'",
    turns: "x'",
    seen: 'BBBBBLUBRDURRRRRRUFRFUUUUUULFFFFFFFRLLLLLBLLBDDDDDDBDD',
    plain: 'FRFUUUUUURRDRRUURRLFFFFFFFRDDBDDDDDDLBBLLLLLLRBULBBBBB',
  ),
  (
    top: Face.up,
    front: Face.front,
    moves: "M U M' U2 M U M'",
    turns: 'z y',
    seen: 'LLLLLLLULBBBBBBBBBUFURUUUUURLRRRRRRRFFFFFUFFFDDDDDDDDD',
    plain: 'UUUFUUURURLRRRRRRRFUFFFFFFFDDDDDDDDDLULLLLLLLBBBBBBBBB',
  ),
  (
    top: Face.down,
    front: Face.front,
    moves: "y2 F z' L Dw M2 Bw'",
    turns: "x y'",
    seen: 'BDLUUFRDLBRBBBUBBUDLULRULDUUBRUDRLLFDLFDFFDFFDRRRLFRBF',
    plain: 'FFDFFDFLDRFFRLBDRRRUBDUDLFLBRBBBUBBULLDDRLUUULUULDBFRR',
  ),
  (
    top: Face.left,
    front: Face.up,
    moves: "R M U' x F2 Lw E'",
    turns: 'y2 z',
    seen: 'FDFBRBRDUFRDUDLUDLUFLLFBRFBBULBLRBRDULBUUUDDDRLRFBRFFL',
    plain: 'UUFDDRLLDFBUDRDFBRFFRFBLLRRDUUDULDUBLRDULRBBBLBBFFFULR',
  ),
  (
    top: Face.back,
    front: Face.left,
    moves: "Fw S R' y' U2 M2 Bw'",
    turns: "x z' y",
    seen: 'LLFBBDBBDLLRBRLURRDUFDUDBUBLRLUFFRRBURRFLFFLDUFFBDUUDD',
    plain: 'UBLRRLRLRFDDLBBLBBUBUDDFDUFFFULLRDFRLFBRFRLURFDBUUUDDB',
  ),
];

/// Il cubo risolto, tenuto standard, dopo `Uw` e poi una rotazione `x` della
/// vista.
const _afterUwX = 'RRRRRRFFFRBBRBBRBBDDDDDDDDDBBBLLLLLLFFLFFLFFLUUUUUUUUU';

/// I colori dopo la rotazione [turn] della vista da sola.
String _screenAfterTurn(String turn) =>
    _singleTurns.firstWhere((entry) => entry.$1 == turn).$2;

/// Lo stato del cubo dopo le mosse del cubo [notation], dal risolto.
CubeState _state(String notation) =>
    CubeState.solved.applyAll(readMoves(notation));

/// L'orientazione con le facce del cubo [top] in alto e [front] davanti.
Orientation _held(Face top, Face front) =>
    Orientation.fromTopAndFront(top: top, front: front);

/// Le rotazioni della vista scritte come le rotazioni del cubo intero.
List<RotationMove> _turnsOf(String notation) =>
    WrittenMove.parseAll(notation).cast<RotationMove>();

/// Gira la vista con le rotazioni di [notation], una dopo l'altra.
void _turn(Cube3DPresenter presenter, String notation) {
  for (final rotation in _turnsOf(notation)) {
    presenter.rotateView(rotation.axis, rotation.turn);
  }
}

/// Mostra tutte le mosse scritte di [notation] nella forma scritta.
void _showWritten(Cube3DPresenter presenter, String notation) {
  for (final move in WrittenMove.parseAll(notation)) {
    presenter.showWrittenMove(move);
  }
}

/// Dice come è tenuto il cubo, per i nomi dei test.
String _heldText(Face top, Face front) =>
    '${top.letter} in alto, ${front.letter} davanti';

void main() {
  late FakeScene3D scene;
  late Cube3DPresenter presenter;

  setUp(() {
    scene = FakeScene3D();
    presenter = Cube3DPresenter(scene);
  });

  group('Cube3DPresenter, rotazione della vista', () {
    group("all'inizio", () {
      test('la vista non è girata', () {
        expect(presenter.viewTurn, Orientation.standard);
        expect(presenter.isViewTurned, isFalse);
      });
    });

    group('rotateView', () {
      test('fa girare il cubo intero di quella rotazione', () {
        presenter.rotateView(RotationAxis.x, Turn.clockwise);

        expect(scene.calls, ['animateRotation x']);
        expect(presenter.isViewTurned, isTrue);
      });

      test('ogni rotazione da sola segue il modello', () {
        for (final (turn, seen) in _singleTurns) {
          scene = FakeScene3D();
          presenter = Cube3DPresenter(scene);
          presenter.showState(_state(_singleScramble), Orientation.standard);

          _turn(presenter, turn);

          expect(scene.screen, seen, reason: turn);
        }
      });

      for (final row in _viewCases) {
        final held = _heldText(row.top, row.front);
        test('i colori seguono il modello: ${row.turns} ($held)', () {
          presenter.showState(_state(row.scramble), _held(row.top, row.front));
          final turns = _turnsOf(row.turns);
          expect(turns, hasLength(row.seen.length));

          for (var i = 0; i < turns.length; i++) {
            presenter.rotateView(turns[i].axis, turns[i].turn);

            expect(scene.screen, row.seen[i], reason: 'dopo ${turns[i]}');
          }
        });
      }

      test('non cambia lo stato del cubo né come è tenuto in mano', () {
        final held = _held(Face.back, Face.left);
        final state = _state(_singleScramble);
        presenter.showState(state, held);

        _turn(presenter, "x y' z2");

        expect(presenter.cubeState, state);
        expect(presenter.hand, held);
      });

      test('un giro e il suo inverso riportano la vista di prima', () {
        presenter.showState(_state(_singleScramble), Orientation.standard);
        final before = scene.screen;

        for (final axis in RotationAxis.values) {
          for (final turn in Turn.values) {
            final name = '${axis.letter}${turn.suffix}';

            presenter.rotateView(axis, turn);
            presenter.rotateView(axis, turn.inverse);

            expect(scene.screen, before, reason: name);
            expect(presenter.isViewTurned, isFalse, reason: name);
          }
        }
      });

      test('quattro quarti di giro riportano la vista di prima', () {
        presenter.showState(_state(_singleScramble), Orientation.standard);
        final before = scene.screen;

        for (final axis in RotationAxis.values) {
          for (var i = 0; i < 4; i++) {
            presenter.rotateView(axis, Turn.clockwise);
          }

          expect(scene.screen, before, reason: axis.letter);
          expect(presenter.isViewTurned, isFalse, reason: axis.letter);
        }
      });

      test('due quarti di giro sono un mezzo giro', () {
        for (final axis in RotationAxis.values) {
          final twice = Cube3DPresenter(FakeScene3D());

          twice.rotateView(axis, Turn.clockwise);
          twice.rotateView(axis, Turn.clockwise);

          expect(
            twice.viewTurn,
            Orientation.standard.rotated(axis, Turn.half),
            reason: axis.letter,
          );
        }
      });

      test('x poi y è diverso da y poi x', () {
        final otherScene = FakeScene3D();
        final other = Cube3DPresenter(otherScene);
        presenter.showState(_state(_singleScramble), Orientation.standard);
        other.showState(_state(_singleScramble), Orientation.standard);

        _turn(presenter, 'x y');
        _turn(other, 'y x');

        expect(presenter.viewTurn, isNot(other.viewTurn));
        expect(scene.screen, isNot(otherScene.screen));
      });

      test('la vista girata è allineata alla mano, ma non coincide', () {
        presenter.showState(_state(_singleScramble), Orientation.standard);

        presenter.rotateView(RotationAxis.x, Turn.clockwise);

        expect(presenter.isAligned, isTrue);
        expect(presenter.view, isNot(presenter.hand));
      });

      test('porta la vista alla mano se era rimasta indietro', () {
        _showWritten(presenter, 'Uw');
        expect(presenter.isAligned, isFalse);

        presenter.rotateView(RotationAxis.x, Turn.clockwise);

        expect(presenter.isAligned, isTrue);
        expect(scene.screen, _afterUwX);
      });
    });

    group('resetView', () {
      test('riporta la vista come era, anche dopo le mosse del cubo', () {
        for (final row in _liveCases) {
          final held = _held(row.top, row.front);
          scene = FakeScene3D();
          presenter = Cube3DPresenter(scene);
          presenter.showState(CubeState.solved, held);
          _turn(presenter, row.turns);
          for (final move in readMoves(row.moves)) {
            presenter.showCubeMove(move);
          }
          scene.calls.clear();

          presenter.resetView();

          expect(scene.calls, hasLength(1), reason: row.turns);
          expect(
            scene.calls.single,
            startsWith('animateRotation'),
            reason: row.turns,
          );
          expect(scene.screen, row.plain, reason: row.turns);
          expect(presenter.isViewTurned, isFalse, reason: row.turns);
          expect(presenter.viewTurn, Orientation.standard, reason: row.turns);
          expect(presenter.hand, held, reason: row.turns);
        }
      });

      test('non fa nulla se la vista non è girata', () {
        presenter.showState(_state(_singleScramble), Orientation.standard);
        scene.calls.clear();

        presenter.resetView();

        expect(scene.calls, isEmpty);
        expect(presenter.isViewTurned, isFalse);
      });
    });

    group('holdAs', () {
      /// I colori del cubo risolto in ogni posizione (U, R, F, D, L, B, nove
      /// caselle ciascuna), dalle lettere dei centri che l'utente vede.
      String solvedSeen(String centers) =>
          [for (final c in centers.split('')) c * 9].join();

      /// Il cubo risolto tenuto standard.
      final standardSolved = solvedSeen('URFDLB');

      /// Con il giallo in alto e il verde davanti: in alto il centro D, a
      /// destra L, davanti F, in basso U, a sinistra R, dietro B.
      final yellowTopSolved = solvedSeen('DLFURB');

      /// Con il bianco in alto e il rosso davanti: a destra il blu, a sinistra
      /// il verde, dietro l'arancione.
      final redFrontSolved = solvedSeen('UBRDFL');

      test('fa girare il cubo fino alla nuova orientazione', () {
        final held = _held(Face.down, Face.front);

        presenter.holdAs(held);

        expect(scene.calls, ['animateRotation z2']);
        expect(presenter.hand, held);
        expect(presenter.view, held);
        expect(presenter.isAligned, isTrue);
        expect(scene.screen, yellowTopSolved);
      });

      test("mostra anche un'altra orientazione", () {
        presenter.holdAs(_held(Face.up, Face.right));

        expect(scene.screen, redFrontSolved);
      });

      test('non cambia lo stato del cubo', () {
        presenter.showState(_state(_singleScramble), Orientation.standard);
        final held = _held(Face.down, Face.front);

        presenter.holdAs(held);

        expect(presenter.cubeState, _state(_singleScramble));
        expect(scene.userState, held.userStateFor(_state(_singleScramble)));
        expect(scene.orientation, held);
      });

      test('azzera la rotazione della vista', () {
        presenter.rotateView(RotationAxis.x, Turn.clockwise);
        presenter.rotateView(RotationAxis.y, Turn.clockwise);
        expect(presenter.isViewTurned, isTrue);

        presenter.holdAs(_held(Face.down, Face.front));

        expect(presenter.isViewTurned, isFalse);
        expect(presenter.viewTurn, Orientation.standard);
        expect(scene.screen, yellowTopSolved);
      });

      test('azzera la rotazione anche se la mano è la stessa', () {
        presenter.rotateView(RotationAxis.z, Turn.clockwise);
        scene.calls.clear();

        presenter.holdAs(Orientation.standard);

        expect(scene.calls, ["animateRotation z'"]);
        expect(presenter.isViewTurned, isFalse);
        expect(scene.screen, standardSolved);
      });

      test('il ripristino riporta alla nuova orientazione', () {
        final held = _held(Face.down, Face.front);
        presenter.holdAs(held);
        presenter.rotateView(RotationAxis.x, Turn.clockwise);
        expect(scene.screen, isNot(yellowTopSolved));

        presenter.resetView();

        expect(presenter.isViewTurned, isFalse);
        expect(presenter.hand, held);
        expect(scene.screen, yellowTopSolved);
      });

      test('una mossa del cubo gira la faccia dove la vista la mostra', () {
        presenter.holdAs(_held(Face.down, Face.front));
        scene.calls.clear();

        // La faccia U del cubo, con il giallo in alto, sta in basso.
        presenter.showCubeMove(readMoves('U').single);

        expect(scene.calls, ['animateMove D']);
      });

      test('un nuovo stato si mostra nella stessa orientazione', () {
        final held = _held(Face.down, Face.front);
        presenter.holdAs(held);

        presenter.showState(CubeState.solved, held);

        expect(presenter.hand, held);
        expect(scene.screen, yellowTopSolved);
      });
    });

    group('con lo stato e le mosse', () {
      test('uno stato nuovo mantiene la vista girata', () {
        presenter.showState(CubeState.solved, Orientation.standard);
        presenter.rotateView(RotationAxis.x, Turn.clockwise);

        presenter.showState(_state(_singleScramble), Orientation.standard);

        expect(presenter.isViewTurned, isTrue);
        expect(scene.screen, _screenAfterTurn('x'));
      });

      for (final row in _liveCases) {
        final held = _heldText(row.top, row.front);
        test('mosse del cubo con la vista girata: ${row.turns} ($held)', () {
          presenter.showState(CubeState.solved, _held(row.top, row.front));
          _turn(presenter, row.turns);
          scene.calls.clear();

          for (final move in readMoves(row.moves)) {
            presenter.showCubeMove(move);
          }

          expect(scene.calls, row.calls);
          expect(scene.screen, row.seen);
        });
      }

      test('una mossa scritta gira la faccia dove la vista la mostra', () {
        _turn(presenter, 'y');
        scene.calls.clear();

        _showWritten(presenter, "R U'");

        expect(scene.calls, ['animateMove F', "animateMove U'"]);
      });

      for (final row in _writtenViewCases) {
        final held = _heldText(row.top, row.front);
        test('vista prima o dopo le mosse: ${row.moves} ($held)', () {
          presenter.showState(CubeState.solved, _held(row.top, row.front));
          _turn(presenter, row.turns);
          _showWritten(presenter, row.moves);
          presenter.realign();
          expect(scene.screen, row.seen, reason: 'vista girata prima');

          scene = FakeScene3D();
          presenter = Cube3DPresenter(scene);
          presenter.showState(CubeState.solved, _held(row.top, row.front));
          _showWritten(presenter, row.moves);
          _turn(presenter, row.turns);
          expect(scene.screen, row.seen, reason: 'vista girata dopo');

          presenter.resetView();
          expect(scene.screen, row.plain, reason: 'dopo il ripristino');
        });
      }
    });
  });
}
