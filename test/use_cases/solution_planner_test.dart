import 'dart:math';

import 'package:flutter_test/flutter_test.dart';

import 'package:blindsolveit/entities/cube_state.dart';
import 'package:blindsolveit/entities/letter_scheme.dart';
import 'package:blindsolveit/entities/move.dart';
import 'package:blindsolveit/entities/orientation.dart';
import 'package:blindsolveit/entities/sticker_placement.dart';
import 'package:blindsolveit/use_cases/solution_planner.dart';

import '../fixtures/entity_shortcuts.dart';
import '../fixtures/move_text.dart';
import '../fixtures/sticker_text.dart';

/// Posizioni degli spigoli, numerate come in `CubeState` (ordine di Kociemba).
const _ur = 0;
const _uf = 1;
const _ul = 2;
const _ub = 3;
const _dr = 4;
const _df = 5;
const _dl = 6;
const _db = 7;

/// Posizioni degli angoli, numerate come in `CubeState` (ordine di Kociemba).
const _urf = 0;
const _ufl = 1;
const _ulb = 2;
const _ubr = 3;
const _dfr = 4;

/// La Y-perm senza la prima e l'ultima mossa, quella di Old Pochmann: scambia
/// gli angoli LBU e DFR (i loro sticker L e D) e gli spigoli UB e UL.
const _yPerm = "R U' R' U' R U R' F' R U R' U' R' F R";

/// Uno scramble di 12 mosse che non capovolge spigoli (solo F2 e B2).
const _flatScrambleA = "R U2 L' D R2 F2 U' B2 R' D2 L U";

/// Un altro scramble di 12 mosse che non capovolge spigoli.
const _flatScrambleB = "D2 L U2 R' B2 D L2 F2 U' R2 D' L'";

/// Le mosse che non capovolgono spigoli: tutte tranne F, F', B e B'.
const _flatMoves = "U U2 U' D D2 D' L L2 L' R R2 R' F2 B2";

/// Il pianificatore con lo schema Speffz, per un utente che tiene il cubo come
/// dice [orientation].
SolutionPlanner _planner([
  Orientation orientation = Orientation.standard,
  String edgeBuffer = 'B',
  String cornerBuffer = 'E',
]) {
  return SolutionPlanner(
    scheme: LetterScheme.speffz,
    orientation: orientation,
    edgeBuffer: edgeBuffer,
    cornerBuffer: cornerBuffer,
  );
}

/// Le lettere della memo degli spigoli di [state], scritte di seguito: `DC`
/// sono le lettere D e C, in quest'ordine.
String _memo(
  CubeState state, [
  Orientation orientation = Orientation.standard,
  String edgeBuffer = 'B',
]) {
  return _planner(orientation, edgeBuffer).edgeMemo(state).join();
}

/// Le lettere della memo degli angoli di [state], scritte di seguito.
String _cornerMemo(
  CubeState state, [
  Orientation orientation = Orientation.standard,
]) {
  return _planner(orientation).cornerMemo(state).join();
}

/// Lo stato del cubo risolto dopo le mosse scritte in [notation].
CubeState _after(String notation) {
  return CubeState.solved.applyAll(readMoves(notation));
}

/// Un cubo con gli angoli a posto e gli spigoli fuori posto come dice
/// [pieces]: nella posizione `p` sta il pezzo `pieces[p]`, e nelle altre il
/// loro pezzo. I pezzi nelle posizioni di [flipped] sono capovolti, gli altri
/// no; i capovolti vanno a coppie, perché `CubeState` rifiuta un numero
/// dispari. Serve per stati che le mosse non danno con una sequenza corta,
/// come lo scambio di due soli spigoli.
CubeState _edgesAt(Map<int, int> pieces, {Set<int> flipped = const {}}) {
  return stateFromPieces(
    [for (var i = 0; i < 8; i++) i],
    List.filled(8, 0),
    [for (var i = 0; i < 12; i++) pieces[i] ?? i],
    [for (var i = 0; i < 12; i++) flipped.contains(i) ? 1 : 0],
  );
}

/// Un cubo con gli spigoli a posto e gli angoli fuori posto come dice
/// [pieces]: nella posizione `p` sta il pezzo `pieces[p]`, e nelle altre il
/// loro pezzo. [twists] dice, per ogni posizione, di quanti terzi di giro è
/// girato il pezzo che ci sta (1 o 2); la somma delle rotazioni deve essere un
/// multiplo di tre, perché `CubeState` rifiuta le altre.
CubeState _cornersAt(Map<int, int> pieces, {Map<int, int> twists = const {}}) {
  return stateFromPieces(
    [for (var i = 0; i < 8; i++) pieces[i] ?? i],
    [for (var i = 0; i < 8; i++) twists[i] ?? 0],
    [for (var i = 0; i < 12; i++) i],
    List.filled(12, 0),
  );
}

/// L'orientazione con la faccia [top] in alto e [front] davanti.
Orientation _held(Face top, Face front) {
  return Orientation.fromTopAndFront(top: top, front: front);
}

/// L'altro sticker dello stesso spigolo: `UR` diventa `RU`.
String _otherSticker(String sticker) {
  return sticker.split('').reversed.join();
}

/// Esegue le [letters] come scambi sugli sticker e dice se alla fine ogni
/// sticker di spigolo è al suo posto.
///
/// Ogni lettera scambia lo sticker del buffer con quello del bersaglio e, a
/// parte, l'altro sticker del buffer con l'altro del bersaglio. È il modo in
/// cui setup, T-perm e annullamento cambiano gli spigoli, e non usa il
/// pianificatore. Gli sticker sono scritti con le due facce del cubo.
bool _lettersSolveEdges(
  CubeState state,
  List<String> letters,
  Orientation orientation,
) {
  final scheme = LetterScheme.speffz;
  final stickerAt = {
    for (final place in edgeStickerNames)
      place: '${state.edgeStickerAt(edgeSticker(place))}',
  };
  final buffer = '${scheme.edgeWithLetter('B', orientation)}';
  for (final letter in letters) {
    final target = '${scheme.edgeWithLetter(letter, orientation)}';
    _swap(stickerAt, buffer, target);
    _swap(stickerAt, _otherSticker(buffer), _otherSticker(target));
  }
  return stickerAt.entries.every((entry) => entry.key == entry.value);
}

/// Come [_lettersSolveEdges], per gli angoli: ogni lettera scambia lo sticker
/// del buffer con quello del bersaglio e, a parte, il secondo e il terzo
/// sticker del buffer con il secondo e il terzo del bersaglio, sempre in senso
/// orario. Gli sticker sono scritti con le tre facce del cubo.
bool _lettersSolveCorners(
  CubeState state,
  List<String> letters,
  Orientation orientation,
) {
  final scheme = LetterScheme.speffz;
  final stickerAt = {
    for (final place in cornerStickerNames)
      place: '${state.cornerStickerAt(cornerSticker(place))}',
  };
  final buffer = '${scheme.cornerWithLetter('E', orientation)}';
  for (final letter in letters) {
    final target = '${scheme.cornerWithLetter(letter, orientation)}';
    for (var steps = 0; steps < 3; steps++) {
      _swap(stickerAt, _rotated(buffer, steps), _rotated(target, steps));
    }
  }
  return stickerAt.entries.every((entry) => entry.key == entry.value);
}

/// Lo sticker dello stesso angolo [steps] posti più avanti, in senso orario:
/// `ULB` con 1 passo diventa `LBU` e con 2 passi `BUL`.
String _rotated(String sticker, int steps) {
  return sticker.substring(steps) + sticker.substring(0, steps);
}

/// Scambia il contenuto di due posti.
void _swap(Map<String, String> stickerAt, String a, String b) {
  final saved = stickerAt[a]!;
  stickerAt[a] = stickerAt[b]!;
  stickerAt[b] = saved;
}

/// Quante lettere servono con il metodo Old Pochmann per i pezzi dati da
/// [permutation] e [orientation] (quelli di `CubeState`, per gli spigoli o per
/// gli angoli), contando solo i cicli dei pezzi e non il pianificatore: un
/// ciclo che passa dal buffer vuole una lettera in meno dei suoi pezzi, ogni
/// altro ciclo una in più (la lettera di apertura si ripete in chiusura). Un
/// pezzo capovolto o girato al suo posto è un ciclo di un solo pezzo. La
/// torsione dei cicli più lunghi non cambia il conto.
int _expectedLetterCount(
  List<int> permutation,
  List<int> orientation,
  int bufferPosition,
) {
  final seen = <int>{};
  var total = 0;
  for (var start = 0; start < permutation.length; start++) {
    final cycle = <int>[];
    var position = start;
    while (seen.add(position)) {
      cycle.add(position);
      position = permutation[position];
    }
    if (cycle.isEmpty) {
      continue;
    }
    final inPlace = cycle.length == 1;
    if (inPlace && orientation[cycle.first] == 0) {
      continue;
    }
    total += cycle.contains(bufferPosition)
        ? cycle.length - 1
        : cycle.length + 1;
  }
  return total;
}

/// Le diciotto mosse di faccia: ogni faccia con ogni tipo di giro.
final _allMoves = [
  for (final face in Face.values)
    for (final turn in Turn.values) Move(face, turn),
];

/// Da 0 a 30 mosse scelte a caso tra [moves].
List<Move> _randomMoves(Random random, List<Move> moves) {
  final count = random.nextInt(31);
  return [for (var i = 0; i < count; i++) moves[random.nextInt(moves.length)]];
}

/// Le memo scritte di seguito: `[['C', 'D'], ['D', 'C']]` diventa
/// `['CD', 'DC']`.
List<String> _joined(Iterable<List<String>> memos) {
  return [for (final memo in memos) memo.join()];
}

/// Tutte le sequenze di [length] lettere che mettono a posto gli spigoli (o
/// gli angoli, con [corners]) di [state], provando ogni lettera che non sia
/// del pezzo del buffer. Cerca per tentativi, senza usare il pianificatore:
/// serve a controllare le memo plausibili con un metodo diverso dal loro.
Set<String> _solvingSequences(
  CubeState state,
  int length, {
  required bool corners,
}) {
  final scheme = LetterScheme.speffz;
  const standard = Orientation.standard;
  final stickerAt = {
    for (final place in corners ? cornerStickerNames : edgeStickerNames)
      place: corners
          ? '${state.cornerStickerAt(cornerSticker(place))}'
          : '${state.edgeStickerAt(edgeSticker(place))}',
  };
  final bufferName = corners
      ? '${scheme.cornerWithLetter('E', standard)}'
      : '${scheme.edgeWithLetter('B', standard)}';
  final targets = <String, String>{
    for (final letter in scheme.letters)
      letter: corners
          ? '${scheme.cornerWithLetter(letter, standard)}'
          : '${scheme.edgeWithLetter(letter, standard)}',
  }..removeWhere((letter, name) => _sameStickers(name, bufferName));
  final stickersPerPiece = corners ? 3 : 2;
  final found = <String>{};

  void search(String letters) {
    if (letters.length == length) {
      if (stickerAt.entries.every((entry) => entry.key == entry.value)) {
        found.add(letters);
      }
      return;
    }
    for (final MapEntry(key: letter, value: name) in targets.entries) {
      for (var step = 0; step < stickersPerPiece; step++) {
        _swap(stickerAt, _rotated(bufferName, step), _rotated(name, step));
      }
      search(letters + letter);
      for (var step = 0; step < stickersPerPiece; step++) {
        _swap(stickerAt, _rotated(bufferName, step), _rotated(name, step));
      }
    }
  }

  search('');
  return found;
}

/// Vero se i due sticker sono dello stesso pezzo, cioè hanno le stesse facce
/// (in un altro ordine, per un altro sticker dello stesso pezzo).
bool _sameStickers(String a, String b) {
  String sorted(String name) => (name.split('')..sort()).join();
  return sorted(a) == sorted(b);
}

/// Le proprietà che valgono per ogni stato, provate su 240 stati raggiunti con
/// mosse scelte tra [moves], dieci per ognuna delle 24 orientazioni, sempre
/// gli stessi (Random con [seed]). Ogni caso è la sequenza di mosse, lo stato
/// che dà e l'orientazione dell'utente.
void _checkRandomStates(String description, List<Move> moves, int seed) {
  group('SolutionPlanner: $description', () {
    final random = Random(seed);
    final cases = <(List<Move>, CubeState, Orientation)>[];
    for (var i = 0; i < 240; i++) {
      final sequence = _randomMoves(random, moves);
      cases.add((
        sequence,
        CubeState.solved.applyAll(sequence),
        Orientation.all[i % 24],
      ));
    }

    test('spigoli: il numero di lettere segue i cicli dei pezzi', () {
      for (final (_, state, orientation) in cases) {
        final bufferPosition = LetterScheme.speffz
            .edgeWithLetter('B', orientation)
            .edgeIndex;
        expect(
          _planner(orientation).edgeMemo(state),
          hasLength(
            _expectedLetterCount(
              state.edgePermutation,
              state.edgeOrientation,
              bufferPosition,
            ),
          ),
          reason: '$state con $orientation',
        );
      }
    });

    test('spigoli: eseguire le lettere come scambi li mette a posto', () {
      for (final (_, state, orientation) in cases) {
        expect(
          _lettersSolveEdges(
            state,
            _planner(orientation).edgeMemo(state),
            orientation,
          ),
          isTrue,
          reason: '$state con $orientation',
        );
      }
    });

    test('spigoli: nessuna lettera cade nel pezzo del buffer (B e M)', () {
      for (final (_, state, orientation) in cases) {
        expect(
          _planner(orientation).edgeMemo(state),
          isNot(anyOf(contains('B'), contains('M'))),
          reason: '$state con $orientation',
        );
      }
    });

    test('angoli: il numero di lettere segue i cicli dei pezzi', () {
      for (final (_, state, orientation) in cases) {
        final bufferPosition = LetterScheme.speffz
            .cornerWithLetter('E', orientation)
            .cornerIndex;
        expect(
          _planner(orientation).cornerMemo(state),
          hasLength(
            _expectedLetterCount(
              state.cornerPermutation,
              state.cornerOrientation,
              bufferPosition,
            ),
          ),
          reason: '$state con $orientation',
        );
      }
    });

    test('angoli: eseguire le lettere come scambi li mette a posto', () {
      for (final (_, state, orientation) in cases) {
        expect(
          _lettersSolveCorners(
            state,
            _planner(orientation).cornerMemo(state),
            orientation,
          ),
          isTrue,
          reason: '$state con $orientation',
        );
      }
    });

    test('angoli: nessuna lettera cade nel pezzo del buffer (A, E e R)', () {
      for (final (_, state, orientation) in cases) {
        expect(
          _planner(orientation).cornerMemo(state),
          isNot(anyOf(contains('A'), contains('E'), contains('R'))),
          reason: '$state con $orientation',
        );
      }
    });

    test('parità: serve se i quarti di giro sono in numero dispari', () {
      // Ogni quarto di giro scambia due pezzi in modo dispari, i mezzi giri
      // no: la parità dipende solo da quanti quarti di giro ci sono.
      for (final (sequence, state, orientation) in cases) {
        final planner = _planner(orientation);
        final quarterTurns = sequence.where((m) => m.turn != Turn.half);
        final odd = quarterTurns.length.isOdd;
        expect(planner.needsParity(state), odd, reason: '$state');
        expect(planner.edgeMemo(state).length.isOdd, odd, reason: '$state');
        expect(planner.cornerMemo(state).length.isOdd, odd, reason: '$state');
      }
    });

    test('plausibili: la prima è la memo e le altre sono diverse', () {
      for (final (_, state, orientation) in cases) {
        final planner = _planner(orientation);
        final edges = planner.plausibleEdgeMemos(state).take(15).toList();
        final corners = planner.plausibleCornerMemos(state).take(15).toList();
        expect(edges.first, planner.edgeMemo(state), reason: '$state');
        expect(corners.first, planner.cornerMemo(state), reason: '$state');
        expect(_joined(edges).toSet(), hasLength(edges.length));
        expect(_joined(corners).toSet(), hasLength(corners.length));
        expect({for (final memo in edges) memo.length}, hasLength(1));
        expect({for (final memo in corners) memo.length}, hasLength(1));
      }
    });

    test('plausibili: sono riconosciute e mettono a posto i pezzi', () {
      for (final (_, state, orientation) in cases) {
        final planner = _planner(orientation);
        for (final memo in planner.plausibleEdgeMemos(state).take(15)) {
          expect(planner.isPlausibleEdgeMemo(state, memo), isTrue);
          expect(_lettersSolveEdges(state, memo, orientation), isTrue);
        }
        for (final memo in planner.plausibleCornerMemos(state).take(15)) {
          expect(planner.isPlausibleCornerMemo(state, memo), isTrue);
          expect(_lettersSolveCorners(state, memo, orientation), isTrue);
        }
      }
    });

    test('plausibili: con una lettera in più o in meno non lo sono', () {
      for (final (_, state, orientation) in cases) {
        final planner = _planner(orientation);
        final edges = planner.edgeMemo(state);
        final corners = planner.cornerMemo(state);
        expect(planner.isPlausibleEdgeMemo(state, [...edges, 'C']), isFalse);
        expect(
          planner.isPlausibleCornerMemo(state, [...corners, 'C']),
          isFalse,
        );
        if (edges.isNotEmpty) {
          expect(planner.isPlausibleEdgeMemo(state, edges.sublist(1)), isFalse);
        }
        if (corners.isNotEmpty) {
          expect(
            planner.isPlausibleCornerMemo(state, corners.sublist(1)),
            isFalse,
          );
        }
      }
    });
  });
}

void main() {
  group('SolutionPlanner.edgeMemo: casi semplici', () {
    test('il cubo risolto non ha lettere', () {
      expect(_memo(CubeState.solved), '');
    });

    test('la T-perm scambia UR e UL: una lettera, D (lo sticker U di UL)', () {
      // Nel buffer sta il pezzo UL, che va nel posto D. Dopo lo scambio nel
      // buffer torna il pezzo UR: il ciclo è chiuso.
      expect(_memo(_after(tPermNotation)), 'D');
    });

    test('un 3-ciclo che passa dal buffer vuole due lettere: D e C', () {
      // In UR sta il pezzo UL (lettera D), in UL il pezzo UF (lettera C),
      // in UF il pezzo UR, che chiude il ciclo.
      expect(_memo(_edgesAt({_ur: _ul, _ul: _uf, _uf: _ur})), 'DC');
    });

    test('lo stesso 3-ciclo girato al contrario: C e D', () {
      expect(_memo(_edgesAt({_ur: _uf, _uf: _ul, _ul: _ur})), 'CD');
    });

    test('due spigoli scambiati fuori dal buffer: tre lettere, C D C', () {
      // Il buffer è a posto, quindi si apre un ciclo con la lettera più bassa
      // tra gli sticker fuori posto (C, D, E, I): C. Il buffer va in UF, nel
      // buffer arriva UL (D), poi UF (C) rimette il pezzo del buffer a posto:
      // la lettera di apertura si ripete in chiusura.
      expect(_memo(_edgesAt({_uf: _ul, _ul: _uf})), 'CDC');
    });

    test('un 3-ciclo fuori dal buffer: quattro lettere, A D C A', () {
      expect(_memo(_edgesAt({_uf: _ub, _ul: _uf, _ub: _ul})), 'ADCA');
    });

    test('lo stesso 3-ciclo fuori dal buffer, al contrario: A C D A', () {
      expect(_memo(_edgesAt({_uf: _ul, _ul: _ub, _ub: _uf})), 'ACDA');
    });

    test('un ciclo del buffer e poi uno fuori: D C, poi K S K', () {
      final state = _edgesAt({
        _ur: _ul,
        _ul: _uf,
        _uf: _ur,
        _df: _db,
        _db: _df,
      });
      expect(_memo(state), 'DCKSK');
    });

    test('due cicli fuori dal buffer: si parte dalla lettera più bassa', () {
      // UF e UL (lettere C, D, E, I) vengono prima di DR e DL (G, O, V, X).
      final state = _edgesAt({_uf: _ul, _ul: _uf, _dr: _dl, _dl: _dr});
      expect(_memo(state), 'CDCGOG');
    });

    test('uno scramble di 12 mosse senza spigoli capovolti', () {
      expect(_memo(_after(_flatScrambleA)), 'TDLCJRXAVWA');
    });

    test('un secondo scramble di 12 mosse senza spigoli capovolti', () {
      expect(_memo(_after(_flatScrambleB)), 'WATXDRULAJVJ');
    });
  });

  group('SolutionPlanner.edgeMemo: spigoli capovolti', () {
    test('due spigoli capovolti al loro posto: due lettere ciascuno', () {
      // UF e UL sono al loro posto ma capovolti. Si apre con C (lo sticker U
      // di UF), poi I (l'altro sticker di UF): UF è a posto e il buffer resta
      // capovolto. D ed E fanno lo stesso con UL e rimettono a posto il buffer.
      final state = _edgesAt({}, flipped: {_uf, _ul});
      expect(_memo(state), 'CIDE');
    });

    test('buffer e un altro spigolo capovolti: bastano due lettere', () {
      // Il buffer capovolto non ha lettere. C e I mettono a posto UF e, di
      // passaggio, anche il buffer.
      expect(_memo(_edgesAt({}, flipped: {_ur, _uf})), 'CI');
    });

    test('tutti i dodici spigoli capovolti: una coppia per ogni spigolo', () {
      // Undici coppie, una per ogni spigolo tranne il buffer: AQ (UB), CI
      // (UF), DE (UL), FL (FL), GX (DL), HR (BL), JP (FR), KU (DF), NT (BR),
      // OV (DR), SW (DB).
      final state = _edgesAt({}, flipped: {for (var i = 0; i < 12; i++) i});
      expect(_memo(state), 'AQCIDEFLGXHRJPKUNTOVSW');
    });

    test('un 3-ciclo del buffer con un pezzo capovolto: D I, poi K U', () {
      // In UR sta il pezzo UL (D). Poi arriva il pezzo UF, capovolto: nel
      // buffer c'è il suo sticker F, quindi la lettera è I e non C. DF è
      // capovolto al suo posto: K e U.
      final state = _edgesAt(
        {_ur: _ul, _ul: _uf, _uf: _ur},
        flipped: {_ul, _df},
      );
      expect(_memo(state), 'DIKU');
    });

    test("un ciclo fuori dal buffer con un capovolto chiude con l'altro", () {
      // UF e UL scambiati, con il pezzo in UF capovolto: si apre con C e si
      // chiude con I, l'altro sticker di UF, invece che con C. DB è capovolto
      // al suo posto: S e W.
      final state = _edgesAt({_uf: _ul, _ul: _uf}, flipped: {_uf, _db});
      expect(_memo(state), 'CEISW');
    });

    test('la mossa F capovolge quattro spigoli e li cicla: cinque lettere', () {
      expect(_memo(_after('F')), 'CFUPC');
    });

    test('uno scramble di 12 mosse con F e B di un quarto di giro', () {
      expect(_memo(_after(scrambleNotation)), 'FSTXOAUCPREQ');
    });
  });

  group('SolutionPlanner.cornerMemo: casi semplici', () {
    // Il buffer è E (lo sticker L di LBU). I valori attesi vengono da un
    // modello fisico del cubo, dove ogni lettera è eseguita davvero con
    // setup, Y-perm ridotta e annullamento.
    test('il cubo risolto non ha lettere', () {
      expect(_cornerMemo(CubeState.solved), '');
    });

    test('la T-perm scambia URF e UBR: tre lettere, B C B', () {
      // Il buffer è a posto: si apre con la lettera più bassa tra gli sticker
      // fuori posto (B, C, J, M, N, Q), cioè B, e si chiude ripetendola.
      expect(_cornerMemo(_after(tPermNotation)), 'BCB');
    });

    test('la Y-perm ridotta scambia LBU e DFR: una lettera, V', () {
      // Nel buffer c'è lo sticker D di DFR, che è la lettera V: il bersaglio
      // della Y-perm ridotta.
      expect(_cornerMemo(_after(_yPerm)), 'V');
    });

    test('un 3-ciclo che passa dal buffer vuole due lettere: I e M', () {
      // In ULB sta il pezzo UFL, e nel posto E c'è il suo sticker F (lettera
      // I). Poi arriva il pezzo URF, con il suo sticker R nel posto E
      // (lettera M). In URF sta il pezzo ULB, che chiude il ciclo.
      expect(
        _cornerMemo(_cornersAt({_ulb: _ufl, _ufl: _urf, _urf: _ulb})),
        'IM',
      );
    });

    test('lo stesso 3-ciclo girato al contrario: M e I', () {
      expect(
        _cornerMemo(_cornersAt({_ulb: _urf, _urf: _ufl, _ufl: _ulb})),
        'MI',
      );
    });

    test('due angoli scambiati fuori dal buffer: tre lettere, B D B', () {
      expect(_cornerMemo(_cornersAt({_ufl: _ubr, _ubr: _ufl})), 'BDB');
    });

    test('un 3-ciclo fuori dal buffer: quattro lettere, B V D B', () {
      final state = _cornersAt({_ufl: _ubr, _ubr: _dfr, _dfr: _ufl});
      expect(_cornerMemo(state), 'BVDB');
    });

    test('due angoli girati al loro posto: due lettere ciascuno', () {
      // URF girato di un terzo e UFL di due terzi. Per ognuno servono due dei
      // suoi tre sticker: C e J per URF, D e I per UFL.
      final state = _cornersAt({}, twists: {_urf: 1, _ufl: 2});
      expect(_cornerMemo(state), 'CJDI');
    });

    test('buffer e un altro angolo girati: bastano due lettere', () {
      // Il buffer girato non ha lettere: C e M mettono a posto URF e, di
      // passaggio, anche il buffer.
      final state = _cornersAt({}, twists: {_ulb: 1, _urf: 2});
      expect(_cornerMemo(state), 'CM');
    });

    test('un 3-ciclo del buffer con angoli girati: D M', () {
      final state = _cornersAt(
        {_ulb: _ufl, _ufl: _urf, _urf: _ulb},
        twists: {_ulb: 1, _ufl: 2},
      );
      expect(_cornerMemo(state), 'DM');
    });

    test('un 3-ciclo fuori dal buffer con angoli girati: B P D B', () {
      final state = _cornersAt(
        {_ufl: _ubr, _ubr: _dfr, _dfr: _ufl},
        twists: {_ubr: 1, _dfr: 2},
      );
      expect(_cornerMemo(state), 'BPDB');
    });

    test('tutti gli angoli girati: sette coppie di lettere', () {
      // Una coppia per ogni angolo tranne il buffer (le rotazioni sono 1 e 2
      // a turno, e la somma è 12, multiplo di tre).
      final state = _cornersAt(
        {},
        twists: {for (var i = 0; i < 8; i++) i: i.isEven ? 1 : 2},
      );
      expect(_cornerMemo(state), 'BQCJDIGLHSKVOT');
    });

    test('un quarto di giro di R: cinque lettere', () {
      expect(_cornerMemo(_after('R')), 'BJVTB');
    });

    test('uno scramble di 12 mosse', () {
      expect(_cornerMemo(_after(scrambleNotation)), 'BFOHJLPN');
    });
  });

  group("SolutionPlanner.cornerMemo: orientazione dell'utente", () {
    // Come per gli spigoli, i valori attesi vengono dal modello fisico.
    test('alto D e davanti F (z2): le lettere cambiano', () {
      final z2 = _held(Face.down, Face.front);
      expect(_cornerMemo(_after(tPermNotation), z2), 'GSG');
      expect(_cornerMemo(_after(scrambleNotation), z2), 'NLJFHKOT');
    });

    test('alto U e davanti R (y): le lettere cambiano', () {
      final y = _held(Face.up, Face.right);
      expect(_cornerMemo(_after(tPermNotation), y), 'CDC');
      expect(_cornerMemo(_after(scrambleNotation), y), 'VOISGMBQ');
    });
  });

  group('SolutionPlanner.plausibleEdgeMemos', () {
    // Le liste sono nell'ordine in cui escono: prima la memo canonica, poi
    // quelle che aprono il ciclo con un'altra lettera, in ordine di lettera.
    // Le sequenze vengono da un modello fisico del cubo.
    test('il cubo risolto ha una sola memo, vuota', () {
      final memos = _planner().plausibleEdgeMemos(CubeState.solved);
      expect(_joined(memos), ['']);
    });

    test('la T-perm ha una sola memo: D', () {
      final memos = _planner().plausibleEdgeMemos(_after(tPermNotation));
      expect(_joined(memos), ['D']);
    });

    test('un 3-ciclo che passa dal buffer ha una sola memo: D C', () {
      // La prima lettera è obbligata (il pezzo che sta nel buffer) e il ciclo
      // si chiude da solo: non c'è nessuna scelta.
      final state = _edgesAt({_ur: _ul, _ul: _uf, _uf: _ur});
      expect(_joined(_planner().plausibleEdgeMemos(state)), ['DC']);
    });

    test('due spigoli scambiati fuori dal buffer: quattro memo', () {
      // Si può aprire con uno qualsiasi dei quattro sticker fuori posto:
      // C e I (UF), D ed E (UL). Il ciclo si chiude ripetendo la lettera.
      final state = _edgesAt({_uf: _ul, _ul: _uf});
      expect(_joined(_planner().plausibleEdgeMemos(state)), [
        'CDC',
        'DCD',
        'EIE',
        'IEI',
      ]);
    });

    test('un 3-ciclo fuori dal buffer: sei memo', () {
      // Sei sticker fuori posto da cui aprire (A e Q, C e I, D ed E), ma a
      // ogni apertura il ciclo gira in un solo verso.
      final state = _edgesAt({_uf: _ub, _ul: _uf, _ub: _ul});
      expect(_joined(_planner().plausibleEdgeMemos(state)), [
        'ADCA',
        'CADC',
        'DCAD',
        'EIQE',
        'IQEI',
        'QEIQ',
      ]);
    });

    test('due scambi separati fuori dal buffer: trentadue memo', () {
      // Due cicli distinti, UF con UL e DR con DL. Il primo si apre con uno
      // degli otto sticker fuori posto (C e I, D ed E, G e X, O e V) e si
      // chiude ripetendo la lettera; il secondo si apre con uno dei quattro
      // sticker dell'altra coppia: 8 per 4 sono 32 memo, in ordine di lettera.
      // La ricerca esaustiva trova 96 sequenze minime di sei lettere, ma le
      // altre 64 mescolano i cicli e non si ricavano seguendo la memo.
      final state = _edgesAt({_uf: _ul, _ul: _uf, _dr: _dl, _dl: _dr});
      expect(_joined(_planner().plausibleEdgeMemos(state)), [
        'CDCGOG',
        'CDCOGO',
        'CDCVXV',
        'CDCXVX',
        'DCDGOG',
        'DCDOGO',
        'DCDVXV',
        'DCDXVX',
        'EIEGOG',
        'EIEOGO',
        'EIEVXV',
        'EIEXVX',
        'GOGCDC',
        'GOGDCD',
        'GOGEIE',
        'GOGIEI',
        'IEIGOG',
        'IEIOGO',
        'IEIVXV',
        'IEIXVX',
        'OGOCDC',
        'OGODCD',
        'OGOEIE',
        'OGOIEI',
        'VXVCDC',
        'VXVDCD',
        'VXVEIE',
        'VXVIEI',
        'XVXCDC',
        'XVXDCD',
        'XVXEIE',
        'XVXIEI',
      ]);
    });

    test('due spigoli capovolti: otto memo, con tutti gli ordini', () {
      // Si apre con uno dei quattro sticker di UF e UL; l'altro sticker dello
      // stesso pezzo segue subito, e poi si passa all'altro spigolo.
      final state = _edgesAt({}, flipped: {_uf, _ul});
      expect(_joined(_planner().plausibleEdgeMemos(state)), [
        'CIDE',
        'CIED',
        'DECI',
        'DEIC',
        'EDCI',
        'EDIC',
        'ICDE',
        'ICED',
      ]);
    });

    test('il buffer e un altro spigolo capovolti: due memo', () {
      final state = _edgesAt({}, flipped: {_ur, _uf});
      expect(_joined(_planner().plausibleEdgeMemos(state)), ['CI', 'IC']);
    });

    test('tutti gli spigoli capovolti: miliardi di memo, ne bastano tre', () {
      // Sono più di 80 miliardi: l'elenco si genera man mano, e `take` ne
      // calcola solo tre, la prima delle quali è la memo canonica.
      final state = _edgesAt({}, flipped: {for (var i = 0; i < 12; i++) i});
      final memos = _planner().plausibleEdgeMemos(state).take(3).toList();
      expect(memos, hasLength(3));
      expect(memos.first, _planner().edgeMemo(state));
    });
  });

  group('SolutionPlanner.plausibleCornerMemos', () {
    test('il cubo risolto ha una sola memo, vuota', () {
      final memos = _planner().plausibleCornerMemos(CubeState.solved);
      expect(_joined(memos), ['']);
    });

    test('un 3-ciclo che passa dal buffer ha una sola memo: I M', () {
      final state = _cornersAt({_ulb: _ufl, _ufl: _urf, _urf: _ulb});
      expect(_joined(_planner().plausibleCornerMemos(state)), ['IM']);
    });

    test('due angoli scambiati fuori dal buffer: sei memo', () {
      // Sei sticker fuori posto da cui aprire: B, N e Q per UBR, D, F e I per
      // UFL.
      final state = _cornersAt({_ufl: _ubr, _ubr: _ufl});
      expect(_joined(_planner().plausibleCornerMemos(state)), [
        'BDB',
        'DBD',
        'FNF',
        'IQI',
        'NFN',
        'QIQ',
      ]);
    });

    test('la T-perm: sei memo, una per ogni sticker di URF e UBR', () {
      final memos = _planner().plausibleCornerMemos(_after(tPermNotation));
      expect(_joined(memos), ['BCB', 'CBC', 'JNJ', 'MQM', 'NJN', 'QMQ']);
    });

    test('due angoli girati al loro posto: diciotto memo', () {
      final state = _cornersAt({}, twists: {_urf: 1, _ufl: 2});
      final memos = _joined(_planner().plausibleCornerMemos(state));
      expect(memos, hasLength(18));
      expect(memos.first, 'CJDI');
      expect(memos.last, 'MCIF');
    });
  });

  group('SolutionPlanner: le memo plausibili sono le sequenze minime', () {
    // Controllo con un metodo diverso: la ricerca per tentativi di tutte le
    // sequenze di quella lunghezza che mettono a posto i pezzi. Quando il
    // buffer è a posto e c'è un solo ciclo, coincidono con le memo plausibili;
    // con più cicli o con pezzi girati le plausibili sono una parte delle
    // sequenze minime (la ricerca trova anche quelle che mescolano i cicli).
    test('spigoli: due scambiati, tutte e sole le sequenze di 3 lettere', () {
      final state = _edgesAt({_uf: _ul, _ul: _uf});
      final plausible = _joined(_planner().plausibleEdgeMemos(state)).toSet();
      expect(_solvingSequences(state, 3, corners: false), plausible);
      for (var length = 0; length < 3; length++) {
        expect(_solvingSequences(state, length, corners: false), isEmpty);
      }
    });

    test('spigoli: un 3-ciclo fuori dal buffer, sequenze di 4 lettere', () {
      final state = _edgesAt({_uf: _ub, _ul: _uf, _ub: _ul});
      final plausible = _joined(_planner().plausibleEdgeMemos(state)).toSet();
      expect(_solvingSequences(state, 4, corners: false), plausible);
      expect(_solvingSequences(state, 3, corners: false), isEmpty);
    });

    test('angoli: due scambiati, tutte e sole le sequenze di 3 lettere', () {
      final state = _cornersAt({_ufl: _ubr, _ubr: _ufl});
      final plausible = _joined(_planner().plausibleCornerMemos(state)).toSet();
      expect(_solvingSequences(state, 3, corners: true), plausible);
      expect(_solvingSequences(state, 2, corners: true), isEmpty);
    });

    test('spigoli capovolti: le plausibili sono minime e tra le trovate', () {
      final state = _edgesAt({}, flipped: {_uf, _ul});
      final plausible = _joined(_planner().plausibleEdgeMemos(state)).toSet();
      final found = _solvingSequences(state, 4, corners: false);
      expect(found.containsAll(plausible), isTrue);
      expect(_solvingSequences(state, 3, corners: false), isEmpty);
    });
  });

  group('SolutionPlanner: riconoscere le memo plausibili', () {
    test('spigoli: due scambiati, riconosce le quattro e rifiuta le altre', () {
      final state = _edgesAt({_uf: _ul, _ul: _uf});
      final planner = _planner();
      for (final memo in ['CDC', 'DCD', 'EIE', 'IEI']) {
        expect(planner.isPlausibleEdgeMemo(state, memo.split('')), isTrue);
      }
      // Troppo corta, troppo lunga, sbagliata dopo l'apertura, con una lettera
      // del buffer, vuota.
      for (final memo in ['CD', 'CDCA', 'CDD', 'CBC', 'BDB', '']) {
        expect(planner.isPlausibleEdgeMemo(state, memo.split('')), isFalse);
      }
    });

    test('angoli: due scambiati, riconosce le sei e rifiuta le altre', () {
      final state = _cornersAt({_ufl: _ubr, _ubr: _ufl});
      final planner = _planner();
      for (final memo in ['BDB', 'DBD', 'FNF', 'IQI', 'NFN', 'QIQ']) {
        expect(planner.isPlausibleCornerMemo(state, memo.split('')), isTrue);
      }
      for (final memo in ['BD', 'BDBC', 'BDD', 'BEB', '']) {
        expect(planner.isPlausibleCornerMemo(state, memo.split('')), isFalse);
      }
    });

    test('una lettera che non è nello schema rende la memo non plausibile', () {
      final state = _edgesAt({_uf: _ul, _ul: _uf});
      expect(_planner().isPlausibleEdgeMemo(state, ['C', 'Y', 'C']), isFalse);
      expect(_planner().isPlausibleCornerMemo(state, ['c']), isFalse);
    });
  });

  group('SolutionPlanner.needsParity', () {
    test('serve con un numero dispari di quarti di giro', () {
      // La T-perm e la Y-perm scambiano due pezzi dello stesso tipo, un
      // quarto di giro ne cicla quattro: tutti permutazioni dispari.
      expect(_planner().needsParity(_after(tPermNotation)), isTrue);
      expect(_planner().needsParity(_after(_yPerm)), isTrue);
      expect(_planner().needsParity(_after('R')), isTrue);
    });

    test('non serve con un numero pari di quarti di giro', () {
      expect(_planner().needsParity(CubeState.solved), isFalse);
      expect(_planner().needsParity(_after('R2')), isFalse);
      expect(_planner().needsParity(_after(sexyMoveNotation)), isFalse);
      expect(_planner().needsParity(_after(scrambleNotation)), isFalse);
    });

    test('conta solo la permutazione degli spigoli', () {
      // Due soli spigoli scambiati (uno stato che le mosse non danno): è
      // dispari, e la parità lo dice senza guardare gli angoli.
      expect(_planner().needsParity(_edgesAt({_uf: _ul, _ul: _uf})), isTrue);
    });
  });

  group('SolutionPlanner: il buffer', () {
    test('il buffer degli spigoli di Old Pochmann è B', () {
      expect(_planner().edgeBuffer, 'B');
    });

    test('il buffer degli angoli di Old Pochmann è E', () {
      expect(_planner().cornerBuffer, 'E');
    });

    test('un buffer degli angoli che non è nello schema è rifiutato', () {
      expect(
        () => _planner(Orientation.standard, 'B', 'Y'),
        throwsArgumentError,
      );
    });

    test('con il buffer A (spigolo UB) la T-perm dà tre lettere: B D B', () {
      // UB è a posto: si apre il ciclo con B (lo sticker U di UR), poi D, e
      // B chiude.
      expect(_memo(_after(tPermNotation), Orientation.standard, 'A'), 'BDB');
    });

    test('una lettera di buffer che non è nello schema è rifiutata', () {
      expect(() => _planner(Orientation.standard, 'Y'), throwsArgumentError);
    });
  });

  group("SolutionPlanner.edgeMemo: orientazione dell'utente", () {
    // I valori attesi vengono da un modello fisico del cubo: lo stato si
    // ruota come lo ruota l'utente e la memo si legge con le sue facce.
    test('alto D e davanti F (z2): le lettere cambiano', () {
      final z2 = _held(Face.down, Face.front);
      expect(_memo(_after(tPermNotation), z2), 'GOG');
      expect(_memo(_after(_flatScrambleA), z2), 'XRVJULTAWDA');
    });

    test('alto U e davanti R (y): le lettere cambiano', () {
      final y = _held(Face.up, Face.right);
      expect(_memo(_after(tPermNotation), y), 'ACA');
      expect(_memo(_after(_flatScrambleA), y), 'UVAHDFNWCPA');
    });

    test('alto F e davanti U: le lettere cambiano', () {
      final other = _held(Face.front, Face.up);
      expect(_memo(_after(tPermNotation), other), 'FPF');
      expect(_memo(_after(_flatScrambleA), other), 'IDVTLXJHWUH');
    });

    test('con spigoli capovolti: z2 e y', () {
      final z2 = _held(Face.down, Face.front);
      final y = _held(Face.up, Face.right);
      expect(_memo(_after(scrambleNotation), z2), 'EGJAHCUFTOSI');
      expect(_memo(_after(scrambleNotation), y), 'XDLNQCROPWKI');
    });
  });

  _checkRandomStates(
    'stati a caso senza spigoli capovolti',
    readMoves(_flatMoves),
    39,
  );
  _checkRandomStates(
    'stati a caso, anche con spigoli capovolti',
    _allMoves,
    40,
  );
}
