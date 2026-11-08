import 'package:flutter_test/flutter_test.dart';

import 'package:blindsolveit/entities/cube_state.dart';
import 'package:blindsolveit/entities/move.dart';
import 'package:blindsolveit/entities/move_sequence.dart';
import 'package:blindsolveit/entities/orientation.dart';
import 'package:blindsolveit/entities/written_move.dart';
import 'package:blindsolveit/interface_adapters/presenters/cube_3d_presenter.dart';

import '../../fixtures/fake_scene_3d.dart';
import '../../fixtures/move_text.dart';

// I valori attesi vengono da un modello in Python della card #53: un cubo
// fisico con gli sticker nello spazio, visto da chi lo tiene sempre nello
// stesso modo. Una mossa scritta gira gli strati che stanno in quel punto dello
// spazio (U lo strato in alto, Uw i due in alto, M quello tra sinistra e
// destra, x tutto il cubo), e il colore di uno sticker è quello della faccia
// del cubo a cui appartiene. Il modello non usa le tabelle di Orientation né la
// conversione di MoveSequence.

/// Un caso della forma scritta: le mosse scritte [moves], eseguite da chi tiene
/// in alto la faccia del cubo [top] e davanti [front], partendo dal cubo
/// risolto.
///
/// [seen] ha, per ogni mossa, i 54 colori che l'utente vede dopo averla fatta,
/// nell'ordine di Kociemba (facce U, R, F, D, L, B dell'utente, nove caselle
/// ciascuna), ognuno scritto con la lettera della faccia del cubo a cui
/// appartiene il centro di quel colore.
typedef _WrittenCase = ({
  Face top,
  Face front,
  String moves,
  List<String> seen,
});

/// Un caso della forma del cubo: le mosse del cubo [moves], nel riferimento del
/// cubo, viste da chi tiene in alto [top] e davanti [front]. [seen] è come
/// sopra, dopo l'ultima mossa.
typedef _CubeCase = ({Face top, Face front, String moves, String seen});

const _writtenCases = <_WrittenCase>[
  (
    top: Face.up,
    front: Face.front,
    moves: "R U R' U'",
    seen: [
      'UUFUUFUUFRRRRRRRRRFFDFFDFFDDDBDDBDDBLLLLLLLLLUBBUBBUBB',
      'UUUUUUFFFUBBRRRRRRRRRFFDFFDDDBDDBDDBFFDLLLLLLLLLUBBUBB',
      'UUUUUUFFLBRRBRRURRRRUFFUFFFDDRDDDDDDFFDLLLLLLBLLBBBBBB',
      'UULUUFUUFRRUBRRURRFFDFFUFFFDDRDDDDDDBLLLLLLLLBRRBBBBBB',
    ],
  ),
  (
    top: Face.up,
    front: Face.front,
    moves: "Uw R U R' U' Uw'",
    seen: [
      'UUUUUUUUUBBBBBBRRRRRRRRRFFFDDDDDDDDDFFFFFFLLLLLLLLLBBB',
      'UURUURUUFRBBRBBRBBRRDRRDFFDDDBDDLDDLFFFFFFLLLULLULLUBB',
      'UUUUUUFRRULLRBBRBBRBBRRDFFDDDBDDLDDLRRDFFFLLLFFFULLUBB',
      'UUUUUUFRFLBBLBBURRRBURRUFFRDDBDDDDDDRRDFFFLLLLFFLLLBBB',
      'UUFUURUUFRBULBBURRRRDRRUFFRDDBDDDDDDLFFFFFLLLLBBLLLBBB',
      'FRFUUUUUURRDRRUURRLFFFFFFFRDDBDDDDDDLBBLLLLLLRBULBBBBB',
    ],
  ),
  (
    top: Face.up,
    front: Face.front,
    moves: "Rw U Rw' U'",
    seen: [
      'UFFUFFUFFRRRRRRRRRFDDFDDFDDDBBDBBDBBLLLLLLLLLUUBUUBUUB',
      'UUUFFFFFFUUBRRRRRRRRRFDDFDDDBBDBBDBBFDDLLLLLLLLLUUBUUB',
      'UUUFUUFLLBRRURRURRRUUFFFFFFDRRDDDDDDFDDLLLLLLBBLBBBBBB',
      'UULUULUFFRUUURRURRFDDFFFFFFDRRDDDDDDBBLLLLLLLBRRBBBBBB',
    ],
  ),
  (
    top: Face.up,
    front: Face.front,
    moves: "M U M' U2 M U M'",
    seen: [
      'UBUUBUUBURRRRRRRRRFUFFUFFUFDFDDFDDFDLLLLLLLLLBDBBDBBDB',
      'UUUBBBUUUBDBRRRRRRRRRFUFFUFDFDDFDDFDFUFLLLLLLLLLBDBBDB',
      'URUBUBUUUBDBRRRRRRRFRFFFFFFDDDDDDDLDFUFLLLLLLLULBBBBUB',
      'UUUBUBURUFUFRRRRRRLULFFFFFFDDDDDDDLDBDBLLLLLLRFRBBBBUB',
      'UUUBBBUFUFUFRRRRRRLULFUFFRFDUDDFDDFDBDBLLLLLLRLRBDBBDB',
      'UBUFBUUBURLRRRRRRRFUFFUFFRFDUDDFDDFDLULLLLLLLBDBBDBBDB',
      'UUUFUUURURLRRRRRRRFUFFFFFFFDDDDDDDDDLULLLLLLLBBBBBBBBB',
    ],
  ),
  (
    top: Face.up,
    front: Face.front,
    moves: "E R E' R'",
    seen: [
      'UUUUUUUUURRRFFFRRRFFFLLLFFFDDDDDDDDDLLLBBBLLLBBBRRRBBB',
      'UUFUULUUFRFRRFRRFRFFDLLDFFDDDBDDRDDBLLLBBBLLLUBBURRUBB',
      'UUFUULUUFRFRURRRFRFFDRFRFFDDDBDDRDDBLLLLLDLLLUBBBBBUBB',
      'UUUUUBUUURRRFRFRURFFFRFLFFFDDDDDRDDDLLLLLDLLLBBBRBBBBB',
    ],
  ),
  (
    top: Face.up,
    front: Face.front,
    moves: "S U S' U'",
    seen: [
      'UUULLLUUURURRURRURFFFFFFFFFDDDRRRDDDLDLLDLLDLBBBBBBBBB',
      'ULUULUULUBBBRURRURRURFFFFFFDDDRRRDDDFFFLDLLDLLDLBBBBBB',
      'ULUBUUULUBRBRRRRRRRURFFFFFFDDDFDDDDDFUFLLLLULLDLBBBBBB',
      'UUULULUBURURRRRRRRFUFFFFFFFDDDFDDDDDLDLLLLLULBRBBBBBBB',
    ],
  ),
  (
    top: Face.up,
    front: Face.front,
    moves: "x R U R' x'",
    seen: [
      'FFFFFFFFFRRRRRRRRRDDDDDDDDDBBBBBBBBBLLLLLLLLLUUUUUUUUU',
      'FFDFFDFFDRRRRRRRRRDDBDDBDDBBBUBBUBBULLLLLLLLLFUUFUUFUU',
      'FFFFFFDDDFUURRRRRRRRRDDBDDBBBUBBUBBUDDBLLLLLLLLLFUUFUU',
      'FFFFFFDDLURRURRFRRRRFDDFDDDBBRBBBBBBDDBLLLLLLULLUUUUUU',
      'UUUUUULLURRRRRRUUFFFFFFFDDLRRFDDFDDDLLDLLDLLBBBBBBBRBB',
    ],
  ),
  (
    top: Face.up,
    front: Face.front,
    moves: "Uw Rw' Fw2 Dw Lw' Bw2",
    seen: [
      'UUUUUUUUUBBBBBBRRRRRRRRRFFFDDDDDDDDDFFFFFFLLLLLLLLLBBB',
      'UBBULLULLBBRBBRBBRRUURUUFUUDRRDRRDFFFFFFFFLLLDDLDDLDDB',
      'UBBRRDRRDLLRFFRFFRUUFUURUURLLULLUDFFFBBFBBLBBDDLDDLDDB',
      'UBBRRDRRDLLRUURUURUUFFBBLBBDLLFLLFUUFBBDDLDDBDDLFFRFFR',
      'UUBFBDLBDLLRUURUURDLFFLBFUBRFLRFLLDUBLBBDDFDDDRRFRRFBU',
      'UDLLFRLBDLDFUDBULBDLFFLBFUBRFLDBFBUURUBRUDRLDUBFRRFRRD',
    ],
  ),
  (
    top: Face.up,
    front: Face.front,
    moves: 'M2 E2 S2',
    seen: [
      'UDUUDUUDURRRRRRRRRFBFFBFFBFDUDDUDDUDLLLLLLLLLBFBBFBBFB',
      'UDUUDUUDURRRLLLRRRFBFBFBFBFDUDDUDDUDLLLRRRLLLBFBFBFBFB',
      'UDUDUDUDURLRLRLRLRFBFBFBFBFDUDUDUDUDLRLRLRLRLBFBFBFBFB',
    ],
  ),
  (
    top: Face.down,
    front: Face.front,
    moves: "y2 F z' L Dw M2 Bw'",
    seen: [
      'DDDDDDDDDRRRRRRRRRBBBBBBBBBUUUUUUUUULLLLLLLLLFFFFFFFFF',
      'DDDDDDLLLDRRDRRDRRBBBBBBBBBRRRUUUUUULLULLULLUFFFFFFFFF',
      'RRRRRRDDDRUURUURUUBBBBBBBBBUUULLLLLLDDLDDLDDLFFFFFFFFF',
      'FRRFRRFDDRUURUURUURBBRBBDBBBUUBLLBLLDDDDDDLLLFFLFFLFFU',
      'FRRFRRFDDRUURBBDBBRBBDDDLLLBBBLLULLUDDDFFLFFUFFLRUURUU',
      'FBRFLRFLDRUURBBDBBRUBDUDLFLBRBLRULDUDDDFFLFFUFLLRDURBU',
      'FFDFFDFLDRFFRLBDRRRUBDUDLFLBRBBBUBBULLDDRLUUULUULDBFRR',
    ],
  ),
  (
    top: Face.left,
    front: Face.up,
    moves: "R M U' x F2 Lw E'",
    seen: [
      'LLULLULLUBBBBBBBBBUURUURUURRRDRRDRRDFFFFFFFFFLDDLDDLDD',
      'LDULDULDUBBBBBBBBBULRULRULRRUDRUDRUDFFFFFFFFFLRDLRDLRD',
      'UUUDDDLLLULRBBBBBBFFFULRULRRUDRUDRUDLRDFFFFFFBBBLRDLRD',
      'FFFULRULRBBUBBLBBRRUDRUDRUDDRLDRLBBBDFFRFFLFFLLLDDDUUU',
      'FFFULRLRDFBUFBLFBRDURDURDURRLUDRLBBBDFBRFBLFBLLLDDDUUU',
      'UUFDDRLLDFBUFBLFBRFFRULRLRRDUUDULDUBLRDFFFBBBLBBDRDULR',
      'UUFDDRLLDFBUDRDFBRFFRFBLLRRDUUDULDUBLRDULRBBBLBBFFFULR',
    ],
  ),
  (
    top: Face.back,
    front: Face.left,
    moves: "Fw S R' y' U2 M2 Bw'",
    seen: [
      'BBBDDDDDDBBUBBUBBULLLLLLLLLUUUUUUFFFDFFDFFDFFRRRRRRRRR',
      'BBBFFFDDDBDUBDUBDULLLLLLLLLUUUBBBFFFDUFDUFDUFRRRRRRRRR',
      'BBRFFRDDRUUUDDDBBBLLBLLFLLDUULBBLFFLDUFDUFDUFFRRBRRURR',
      'RRRBFDBFDLLBLLFLLDDUFDUFDUFFBUFBULLLFRRBRRURRUUUDDDBBB',
      'DFBDFBRRRFRRLLFLLDUUUDUFDUFFBUFBULLLLLBBRRURRDUFDDDBBB',
      'DBBDBBRLRFRRLLFLLDUBUDDFDUFFFUFFULRLLLBBRRURRDUFDUDBUB',
      'UBLRRLRLRFDDLBBLBBUBUDDFDUFFFULLRDFRLFBRFRLURFDBUUUDDB',
    ],
  ),
];

/// La sequenza che prova ogni tipo di mossa scritta, per le 24 orientazioni.
const _mixedNotation = "M' U Rw E2 x F S2 Lw' y' B";

/// Per ogni orientazione di partenza (la faccia del cubo in alto e quella
/// davanti, due lettere), i colori che l'utente vede dopo [_mixedNotation].
const _allStarts = <(String, String)>[
  ('UR', 'DULDULDFFLBBLRRFUULUUFFFRDRURUDDBRRBFFFDLRDLBDLRUBBLBB'),
  ('UF', 'DUBDUBDLLBRRBFFLUUBUULLLFDFUFUDDRFFRLLLDBFDBRDBFURRBRR'),
  ('UL', 'DURDURDBBRFFRLLBUURUUBBBLDLULUDDFLLFBBBDRLDRFDRLUFFRFF'),
  ('UB', 'DUFDUFDRRFLLFBBRUUFUURRRBDBUBUDDLBBLRRRDFBDFLDFBULLFLL'),
  ('RU', 'LRDLRDLBBDFFDUUBRRDRRBBBULURURLLFUUFBBBLDULDFLDURFFDFF'),
  ('RF', 'LRBLRBLUUBDDBFFURRBRRUUUFLFRFRLLDFFDUUULBFLBDLBFRDDBDD'),
  ('RD', 'LRULRULFFUBBUDDFRRURRFFFDLDRDRLLBDDBFFFLUDLUBLUDRBBUBB'),
  ('RB', 'LRFLRFLDDFUUFBBDRRFRRDDDBLBRBRLLUBBUDDDLFBLFULFBRUUFUU'),
  ('FU', 'BFDBFDBRRDLLDUURFFDFFRRRUBUFUFBBLUULRRRBDUBDLBDUFLLDLL'),
  ('FR', 'BFLBFLBDDLUULRRDFFLFFDDDRBRFRFBBURRUDDDBLRBLUBLRFUULUU'),
  ('FD', 'BFUBFUBLLURRUDDLFFUFFLLLDBDFDFBBRDDRLLLBUDBURBUDFRRURR'),
  ('FL', 'BFRBFRBUURDDRLLUFFRFFUUULBLFLFBBDLLDUUUBRLBRDBRLFDDRDD'),
  ('DR', 'UDLUDLUBBLFFLRRBDDLDDBBBRURDRDUUFRRFBBBULRULFULRDFFLFF'),
  ('DF', 'UDBUDBURRBLLBFFRDDBDDRRRFUFDFDUULFFLRRRUBFUBLUBFDLLBLL'),
  ('DL', 'UDRUDRUFFRBBRLLFDDRDDFFFLULDLDUUBLLBFFFURLURBURLDBBRBB'),
  ('DB', 'UDFUDFULLFRRFBBLDDFDDLLLBUBDBDUURBBRLLLUFBUFRUFBDRRFRR'),
  ('LU', 'RLDRLDRFFDBBDUUFLLDLLFFFURULULRRBUUBFFFRDURDBRDULBBDBB'),
  ('LF', 'RLBRLBRDDBUUBFFDLLBLLDDDFRFLFLRRUFFUDDDRBFRBURBFLUUBUU'),
  ('LD', 'RLURLURBBUFFUDDBLLULLBBBDRDLDLRRFDDFBBBRUDRUFRUDLFFUFF'),
  ('LB', 'RLFRLFRUUFDDFBBULLFLLUUUBRBLBLRRDBBDUUURFBRFDRFBLDDFDD'),
  ('BU', 'FBDFBDFLLDRRDUULBBDBBLLLUFUBUBFFRUURLLLFDUFDRFDUBRRDRR'),
  ('BR', 'FBLFBLFUULDDLRRUBBLBBUUURFRBRBFFDRRDUUUFLRFLDFLRBDDLDD'),
  ('BD', 'FBUFBUFRRULLUDDRBBUBBRRRDFDBDBFFLDDLRRRFUDFULFUDBLLULL'),
  ('BL', 'FBRFBRFDDRUURLLDBBRBBDDDLFLBLBFFULLUDDDFRLFRUFRLBUURUU'),
];

const _cubeCases = <_CubeCase>[
  (
    top: Face.up,
    front: Face.front,
    moves: "D B U B' U' D'",
    seen: 'FRFUUUUUURRDRRUURRLFFFFFFFRDDBDDDDDDLBBLLLLLLRBULBBBBB',
  ),
  (
    top: Face.down,
    front: Face.front,
    moves: "R U R' U'",
    seen: 'DDDDDDRDDLLLLLLLLBFFFUFFDFFFUUFUULUURRURRBURRBBBBBBRRB',
  ),
  (
    top: Face.left,
    front: Face.up,
    moves: "F2 B' L",
    seen: 'RRRLLLDDDRDUBBBBBBBBBDULDULLRULRULRUDULFFFFFFFFFRDURDU',
  ),
  (
    top: Face.back,
    front: Face.left,
    moves: "R2 D' F U2 B",
    seen: 'LLLBBFFFRURBDUUDUULLBFLRUURRRFBFBBFBFLUDDDRRFDDDLRBLUD',
  ),
  (
    top: Face.right,
    front: Face.down,
    moves: "L2 D' F B2 R U' L' B D2 R2 F'",
    seen: 'BRFLRBLBRDDUFBUDUUDLFFDRDFFRLLDLFBDFUUBBFDULBLBLRUURRR',
  ),
  (
    top: Face.front,
    front: Face.right,
    moves: 'D B',
    seen: 'LFFLFFLFFUUUUUUFRRFRRFRRDDDRRRBBBBBBDDDDDDLLBLLBLLBUUU',
  ),
];

/// Dove la scena riceve le sei mosse del cubo `U R2 F' D L2 B'` quando
/// l'utente tiene in alto la faccia [top] e davanti [front]: la mossa si vede
/// sulla faccia con quel centro, con lo stesso giro. Le posizioni delle facce
/// vengono dal modello.
typedef _Where = ({Face top, Face front, List<String> calls});

const _cubeMovesSeenWhere = <_Where>[
  (
    top: Face.down,
    front: Face.front,
    calls: [
      'animateMove D',
      'animateMove L2',
      "animateMove F'",
      'animateMove U',
      'animateMove R2',
      "animateMove B'",
    ],
  ),
  (
    top: Face.left,
    front: Face.up,
    calls: [
      'animateMove F',
      'animateMove D2',
      "animateMove L'",
      'animateMove B',
      'animateMove U2',
      "animateMove R'",
    ],
  ),
  (
    top: Face.back,
    front: Face.left,
    calls: [
      'animateMove R',
      'animateMove B2',
      "animateMove D'",
      'animateMove L',
      'animateMove F2',
      "animateMove U'",
    ],
  ),
];

/// Una mossa scritta dallo standard: le mosse che la scena riceve e le
/// rotazioni del cubo intero che l'utente fa.
///
/// Le facce vengono dalle regole di `MoveSequence`: `Uw` arriva come `D`, `Rw`
/// come `L`, `Fw` come `B`, `Dw` come `U`, `Lw` come `R`, `Bw` come `F`; `M`
/// come `R L'`, `E` come `U D'`, `S` come `F' B`. Le rotazioni sono quelle
/// della stessa regola: `Uw` gira come y, `Dw` come y', `M` come x'.
typedef _Step = ({
  String move,
  List<String> calls,
  List<(RotationAxis, Turn)> hand,
});

const _steps = <_Step>[
  (move: 'R', calls: ['animateMove R'], hand: []),
  (move: "U'", calls: ["animateMove U'"], hand: []),
  (move: 'F2', calls: ['animateMove F2'], hand: []),
  (
    move: 'Uw',
    calls: ['animateMove D'],
    hand: [(RotationAxis.y, Turn.clockwise)],
  ),
  (
    move: "Uw'",
    calls: ["animateMove D'"],
    hand: [(RotationAxis.y, Turn.counterclockwise)],
  ),
  (move: 'Rw2', calls: ['animateMove L2'], hand: [(RotationAxis.x, Turn.half)]),
  (
    move: 'Fw',
    calls: ['animateMove B'],
    hand: [(RotationAxis.z, Turn.clockwise)],
  ),
  (
    move: 'Dw',
    calls: ['animateMove U'],
    hand: [(RotationAxis.y, Turn.counterclockwise)],
  ),
  (
    move: "Lw'",
    calls: ["animateMove R'"],
    hand: [(RotationAxis.x, Turn.clockwise)],
  ),
  (
    move: 'Bw',
    calls: ['animateMove F'],
    hand: [(RotationAxis.z, Turn.counterclockwise)],
  ),
  (
    move: 'M',
    calls: ['animateMove R', "animateMove L'"],
    hand: [(RotationAxis.x, Turn.counterclockwise)],
  ),
  (
    move: "M'",
    calls: ["animateMove R'", 'animateMove L'],
    hand: [(RotationAxis.x, Turn.clockwise)],
  ),
  (
    move: 'M2',
    calls: ['animateMove R2', 'animateMove L2'],
    hand: [(RotationAxis.x, Turn.half)],
  ),
  (
    move: 'E',
    calls: ['animateMove U', "animateMove D'"],
    hand: [(RotationAxis.y, Turn.counterclockwise)],
  ),
  (
    move: 'S',
    calls: ["animateMove F'", 'animateMove B'],
    hand: [(RotationAxis.z, Turn.clockwise)],
  ),
  (move: 'x', calls: [], hand: [(RotationAxis.x, Turn.clockwise)]),
  (move: "y'", calls: [], hand: [(RotationAxis.y, Turn.counterclockwise)]),
  (move: 'z2', calls: [], hand: [(RotationAxis.z, Turn.half)]),
];

/// La faccia che ha [letter] come lettera di notazione.
Face _face(String letter) =>
    Face.values.firstWhere((face) => face.letter == letter);

/// L'orientazione con le facce del cubo [top] in alto e [front] davanti.
Orientation _held(Face top, Face front) =>
    Orientation.fromTopAndFront(top: top, front: front);

/// L'orientazione che si ottiene dallo standard con le rotazioni [turns] del
/// cubo intero, una dopo l'altra.
Orientation _afterRotations(List<(RotationAxis, Turn)> turns) =>
    Orientation.fromRotations([
      for (final (axis, turn) in turns) RotationMove(axis, turn),
    ]);

/// Mostra tutte le mosse scritte di [notation] nella forma scritta.
void _showWritten(Cube3DPresenter presenter, String notation) {
  for (final move in WrittenMove.parseAll(notation)) {
    presenter.showWrittenMove(move);
  }
}

void main() {
  late FakeScene3D scene;
  late Cube3DPresenter presenter;

  setUp(() {
    scene = FakeScene3D();
    presenter = Cube3DPresenter(scene);
  });

  group('Cube3DPresenter', () {
    group("all'inizio", () {
      test('mostra il cubo risolto, tenuto nello standard', () {
        expect(presenter.cubeState, CubeState.solved);
        expect(presenter.hand, Orientation.standard);
        expect(presenter.view, Orientation.standard);
        expect(presenter.isAligned, isTrue);
      });

      test('non chiama la scena', () {
        expect(scene.calls, isEmpty);
      });
    });

    group('showState', () {
      test("dà alla scena lo stato nel riferimento dell'utente", () {
        final state = CubeState.solved.applyAll(readMoves("R U R' U' F2"));

        for (final orientation in Orientation.all) {
          scene = FakeScene3D();
          presenter = Cube3DPresenter(scene);

          presenter.showState(state, orientation);

          expect(scene.calls, ['showState'], reason: '$orientation');
          expect(
            scene.userState,
            orientation.userStateFor(state),
            reason: '$orientation',
          );
          expect(scene.orientation, orientation, reason: '$orientation');
        }
      });

      test('imposta stato, mano e vista', () {
        final state = CubeState.solved.apply(readMoves('R').single);
        final orientation = _held(Face.down, Face.front);

        presenter.showState(state, orientation);

        expect(presenter.cubeState, state);
        expect(presenter.hand, orientation);
        expect(presenter.view, orientation);
        expect(presenter.isAligned, isTrue);
      });

      test("riallinea la vista a come l'utente tiene il cubo", () {
        _showWritten(presenter, 'y');
        expect(presenter.isAligned, isFalse);

        presenter.showState(CubeState.solved, Orientation.standard);

        expect(presenter.isAligned, isTrue);
        expect(presenter.view, Orientation.standard);
      });

      test('mostra i colori attesi per il cubo risolto', () {
        presenter.showState(CubeState.solved, _held(Face.down, Face.front));

        // Nove caselle per posizione: in alto il centro D, a destra L, davanti
        // F, in basso U, a sinistra R, dietro B.
        final seen = [for (final c in 'DLFURB'.split('')) c * 9].join();
        expect(scene.screen, seen);
      });
    });

    group('forma del cubo', () {
      for (final row in _cubeMovesSeenWhere) {
        final held = '${row.top.letter} in alto, ${row.front.letter} davanti';
        test('la mossa si vede sulla faccia con quel centro ($held)', () {
          presenter.showState(CubeState.solved, _held(row.top, row.front));
          scene.calls.clear();

          for (final move in readMoves("U R2 F' D L2 B'")) {
            presenter.showCubeMove(move);
          }

          expect(scene.calls, row.calls);
        });
      }

      for (final row in _cubeCases) {
        final held = '${row.top.letter} in alto, ${row.front.letter} davanti';
        test('i colori seguono il modello: ${row.moves} ($held)', () {
          presenter.showState(CubeState.solved, _held(row.top, row.front));

          for (final move in readMoves(row.moves)) {
            presenter.showCubeMove(move);
          }

          expect(scene.screen, row.seen);
        });
      }

      test('tiene lo stato del cubo dopo le mosse', () {
        for (final move in readMoves(scrambleNotation)) {
          presenter.showCubeMove(move);
        }

        expect(
          presenter.cubeState,
          CubeState.solved.applyAll(readMoves(scrambleNotation)),
        );
      });

      test("non cambia come l'utente tiene il cubo né la vista", () {
        final held = _held(Face.left, Face.up);
        presenter.showState(CubeState.solved, held);

        for (final move in readMoves(scrambleNotation)) {
          presenter.showCubeMove(move);
        }

        expect(presenter.hand, held);
        expect(presenter.view, held);
        expect(presenter.isAligned, isTrue);
      });

      test('non chiama showState: la scena muove solo la faccia', () {
        for (final move in readMoves("R U R' U'")) {
          presenter.showCubeMove(move);
        }

        expect(scene.calls, [
          'animateMove R',
          'animateMove U',
          "animateMove R'",
          "animateMove U'",
        ]);
      });
    });

    group('forma scritta', () {
      for (final step in _steps) {
        test('${step.move} dallo standard: mosse alla scena e mano', () {
          presenter.showWrittenMove(WrittenMove.tryParse(step.move)!);

          expect(scene.calls, step.calls);
          expect(presenter.hand, _afterRotations(step.hand));
        });
      }

      test("la scena riceve le mosse nel riferimento dell'utente", () {
        for (final orientation in Orientation.all) {
          scene = FakeScene3D();
          presenter = Cube3DPresenter(scene);
          presenter.showState(CubeState.solved, orientation);
          scene.calls.clear();

          _showWritten(presenter, "R U' F2");

          expect(scene.calls, [
            'animateMove R',
            "animateMove U'",
            'animateMove F2',
          ], reason: '$orientation');
        }
      });

      for (final row in _writtenCases) {
        final held = '${row.top.letter} in alto, ${row.front.letter} davanti';
        test('i colori seguono il modello: ${row.moves} ($held)', () {
          presenter.showState(CubeState.solved, _held(row.top, row.front));
          final moves = WrittenMove.parseAll(row.moves);
          expect(moves, hasLength(row.seen.length));

          for (var i = 0; i < moves.length; i++) {
            presenter.showWrittenMove(moves[i]);
            presenter.realign();

            expect(scene.screen, row.seen[i], reason: 'dopo ${moves[i]}');
            expect(scene.orientation, presenter.hand, reason: '${moves[i]}');
          }
        });
      }

      test('i colori seguono il modello fisico per tutte le 24 partenze', () {
        for (final (start, seen) in _allStarts) {
          scene = FakeScene3D();
          presenter = Cube3DPresenter(scene);
          presenter.showState(
            CubeState.solved,
            _held(_face(start[0]), _face(start[1])),
          );

          _showWritten(presenter, _mixedNotation);
          presenter.realign();

          expect(scene.screen, seen, reason: start);
        }
      });

      test('le 24 partenze sono tutte e 24 diverse', () {
        final starts = {for (final (start, _) in _allStarts) start};

        expect(starts, hasLength(24));
        expect({
          for (final start in starts) _held(_face(start[0]), _face(start[1])),
        }, hasLength(24));
      });

      test('tiene lo stato del cubo e la mano della conversione', () {
        final held = _held(Face.back, Face.left);
        presenter.showState(CubeState.solved, held);

        _showWritten(presenter, _mixedNotation);

        final sequence = MoveSequence.parse(_mixedNotation, start: held);
        expect(
          presenter.cubeState,
          CubeState.solved.applyAll(sequence.cubeMoves),
        );
        expect(presenter.hand, sequence.end);
      });

      test('la mossa dello strato centrale arriva come due mosse', () {
        presenter.showWrittenMove(WrittenMove.tryParse('M')!);

        expect(scene.calls, hasLength(2));
        expect(presenter.cubeState.isSolved, isFalse);
      });
    });

    group('allineamento della vista', () {
      test('una mossa di faccia lascia la vista allineata', () {
        _showWritten(presenter, "R U R' U'");

        expect(presenter.isAligned, isTrue);
        expect(presenter.view, Orientation.standard);
      });

      test('una wide gira la faccia opposta e non la vista', () {
        presenter.showWrittenMove(WrittenMove.tryParse('Uw')!);

        expect(scene.calls, ['animateMove D']);
        expect(presenter.isAligned, isFalse);
        expect(presenter.view, Orientation.standard);
        expect(
          presenter.hand,
          _afterRotations([(RotationAxis.y, Turn.clockwise)]),
        );
      });

      test('una rotazione da sola non muove la scena', () {
        presenter.showWrittenMove(WrittenMove.tryParse('x')!);

        expect(scene.calls, isEmpty);
        expect(presenter.isAligned, isFalse);
      });

      test('la mossa scritta successiva porta prima la vista alla mano', () {
        _showWritten(presenter, 'Uw R');

        expect(scene.calls, ['animateMove D', 'showState', 'animateMove R']);
        expect(presenter.isAligned, isTrue);
        expect(
          scene.screen,
          'UURUURUUFRBBRBBRBBRRDRRDFFDDDBDDLDDLFFFFFFLLLULLULLUBB',
        );
      });

      test('realign porta la vista alla mano e annulla la mossa in corso', () {
        _showWritten(presenter, 'y');
        scene.calls.clear();

        presenter.realign();

        expect(scene.calls, ['showState']);
        expect(presenter.isAligned, isTrue);
        expect(scene.orientation, presenter.hand);
        expect(
          scene.userState,
          presenter.hand.userStateFor(presenter.cubeState),
        );
      });

      test('realign non fa nulla se la vista è già allineata', () {
        presenter.realign();
        _showWritten(presenter, "R U R' U'");
        scene.calls.clear();

        presenter.realign();

        expect(scene.calls, isEmpty);
      });
    });

    group('le due forme insieme', () {
      test('dopo una wide la forma del cubo gira la faccia dove si vede', () {
        presenter.showWrittenMove(WrittenMove.tryParse('Uw')!);
        presenter.showCubeMove(readMoves('B').single);

        expect(scene.calls, ['animateMove D', 'animateMove B']);
        expect(presenter.isAligned, isFalse);
        expect(
          scene.screen,
          'RRFUUUUUURRDRRDFFDFFFFFFLLLDDDDDDLLBULLULLUBBRBBRBBRBB',
        );
      });

      test('la forma scritta dopo la forma del cubo riallinea la vista', () {
        presenter.showWrittenMove(WrittenMove.tryParse('Uw')!);
        presenter.showCubeMove(readMoves('B').single);
        scene.calls.clear();

        presenter.showWrittenMove(WrittenMove.tryParse('R')!);

        expect(scene.calls, ['showState', 'animateMove R']);
        expect(presenter.isAligned, isTrue);
        expect(scene.orientation, presenter.hand);
      });

      test('dopo una wide le due forme mostrano cubi diversi', () {
        final written = FakeScene3D();
        Cube3DPresenter(written)
          ..showWrittenMove(WrittenMove.tryParse('Uw')!)
          ..realign();
        final cube = FakeScene3D();
        Cube3DPresenter(cube).showCubeMove(readMoves('D').single);

        expect(
          written.screen,
          'UUUUUUUUUBBBBBBRRRRRRRRRFFFDDDDDDDDDFFFFFFLLLLLLLLLBBB',
        );
        expect(
          cube.screen,
          'UUUUUUUUURRRRRRFFFFFFFFFLLLDDDDDDDDDLLLLLLBBBBBBBBBRRR',
        );
      });

      test('a sequenza finita le due forme tornano uguali', () {
        final written = FakeScene3D();
        final writtenPresenter = Cube3DPresenter(written);
        _showWritten(writtenPresenter, "Uw R U R' U' Uw'");
        writtenPresenter.realign();
        final cube = FakeScene3D();
        final cubePresenter = Cube3DPresenter(cube);
        for (final move in readMoves("D B U B' U' D'")) {
          cubePresenter.showCubeMove(move);
        }

        expect(written.screen, cube.screen);
      });
    });
  });
}
