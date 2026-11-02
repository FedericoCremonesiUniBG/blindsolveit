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
]) {
  return SolutionPlanner(
    scheme: LetterScheme.speffz,
    orientation: orientation,
    edgeBuffer: edgeBuffer,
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

/// Scambia il contenuto di due posti.
void _swap(Map<String, String> stickerAt, String a, String b) {
  final saved = stickerAt[a]!;
  stickerAt[a] = stickerAt[b]!;
  stickerAt[b] = saved;
}

/// Quante lettere servono con il metodo Old Pochmann per gli spigoli di
/// [state], contando solo i cicli dei pezzi e non il pianificatore: un ciclo
/// che passa dal buffer vuole una lettera in meno dei suoi pezzi, ogni altro
/// ciclo una in più (la lettera di apertura si ripete in chiusura). Un pezzo
/// capovolto al suo posto è un ciclo di un solo pezzo. La torsione dei cicli
/// più lunghi non cambia il conto.
int _expectedLetterCount(CubeState state, int bufferPosition) {
  final seen = <int>{};
  var total = 0;
  for (var start = 0; start < 12; start++) {
    final cycle = <int>[];
    var position = start;
    while (seen.add(position)) {
      cycle.add(position);
      position = state.edgePermutation[position];
    }
    if (cycle.isEmpty) {
      continue;
    }
    final inPlace = cycle.length == 1;
    if (inPlace && state.edgeOrientation[cycle.first] == 0) {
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

/// Uno stato a caso raggiunto con da 0 a 30 mosse scelte tra [moves].
CubeState _randomState(Random random, List<Move> moves) {
  final count = random.nextInt(31);
  return CubeState.solved.applyAll([
    for (var i = 0; i < count; i++) moves[random.nextInt(moves.length)],
  ]);
}

/// Le tre proprietà che valgono per ogni stato, provate su 240 stati raggiunti
/// con mosse scelte tra [moves], dieci per ognuna delle 24 orientazioni,
/// sempre gli stessi (Random con [seed]).
void _checkRandomStates(String description, List<Move> moves, int seed) {
  group('SolutionPlanner.edgeMemo: $description', () {
    final random = Random(seed);
    final cases = [
      for (var i = 0; i < 240; i++)
        (_randomState(random, moves), Orientation.all[i % 24]),
    ];

    test('il numero di lettere segue i cicli dei pezzi', () {
      for (final (state, orientation) in cases) {
        final bufferPosition = LetterScheme.speffz
            .edgeWithLetter('B', orientation)
            .edgeIndex;
        expect(
          _planner(orientation).edgeMemo(state),
          hasLength(_expectedLetterCount(state, bufferPosition)),
          reason: '$state con $orientation',
        );
      }
    });

    test('eseguire le lettere come scambi mette a posto gli spigoli', () {
      for (final (state, orientation) in cases) {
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

    test('nessuna lettera cade nel pezzo del buffer (B e M)', () {
      for (final (state, orientation) in cases) {
        expect(
          _planner(orientation).edgeMemo(state),
          isNot(anyOf(contains('B'), contains('M'))),
          reason: '$state con $orientation',
        );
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

  group('SolutionPlanner: il buffer', () {
    test('il buffer degli spigoli di Old Pochmann è B', () {
      expect(_planner().edgeBuffer, 'B');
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