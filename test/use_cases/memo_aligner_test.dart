import 'dart:math';

import 'package:flutter_test/flutter_test.dart';

import 'package:blindsolveit/entities/cube_state.dart';
import 'package:blindsolveit/entities/letter_comparison.dart';
import 'package:blindsolveit/entities/letter_scheme.dart';
import 'package:blindsolveit/entities/orientation.dart';
import 'package:blindsolveit/use_cases/memo_aligner.dart';

import '../fixtures/memo_states.dart';
import '../fixtures/move_text.dart';

const _aligner = MemoAligner();

/// Il confronto delle lettere [observed] con le memo plausibili degli spigoli
/// di [state].
MemoAlignment _alignEdges(
  CubeState state,
  List<String?> observed, [
  Orientation orientation = Orientation.standard,
]) {
  final trace = speffzPlanner(orientation).edgeTrace(state);
  return _aligner.align(trace, observed);
}

/// Come [_alignEdges], per gli angoli.
MemoAlignment _alignCorners(CubeState state, List<String?> observed) {
  return _aligner.align(speffzPlanner().cornerTrace(state), observed);
}

LetterEdit _match(String letter, int observedIndex, int expectedIndex) {
  return LetterEdit(
    kind: LetterEditKind.match,
    observed: letter,
    expected: letter,
    observedIndex: observedIndex,
    expectedIndex: expectedIndex,
  );
}

LetterEdit _substitution(
  String observed,
  String expected,
  int observedIndex,
  int expectedIndex,
) {
  return LetterEdit(
    kind: LetterEditKind.substitution,
    observed: observed,
    expected: expected,
    observedIndex: observedIndex,
    expectedIndex: expectedIndex,
  );
}

LetterEdit _unrecognized(
  String expected,
  int observedIndex,
  int expectedIndex,
) {
  return LetterEdit(
    kind: LetterEditKind.unrecognized,
    expected: expected,
    observedIndex: observedIndex,
    expectedIndex: expectedIndex,
  );
}

LetterEdit _missing(String expected, int expectedIndex) {
  return LetterEdit(
    kind: LetterEditKind.missing,
    expected: expected,
    expectedIndex: expectedIndex,
  );
}

LetterEdit _extra(String observed, int observedIndex) {
  return LetterEdit(
    kind: LetterEditKind.extra,
    observed: observed,
    observedIndex: observedIndex,
  );
}

/// Tre spigoli che girano passando dal buffer: l'unica memo è D C.
final _bufferCycle = edgesAt({
  EdgePlace.ur: EdgePlace.ul,
  EdgePlace.ul: EdgePlace.uf,
  EdgePlace.uf: EdgePlace.ur,
});

/// Due spigoli scambiati fuori dal buffer: le memo sono CDC, DCD, EIE e IEI.
final _swapped = edgesAt({
  EdgePlace.uf: EdgePlace.ul,
  EdgePlace.ul: EdgePlace.uf,
});

/// Due scambi separati, UF con UL e DR con DL: trentadue memo di sei lettere.
final _twoSwaps = edgesAt({
  EdgePlace.uf: EdgePlace.ul,
  EdgePlace.ul: EdgePlace.uf,
  EdgePlace.dr: EdgePlace.dl,
  EdgePlace.dl: EdgePlace.dr,
});

/// Due spigoli capovolti, UF e UL: otto memo di quattro lettere.
final _flippedPair = edgesAt({}, flipped: {EdgePlace.uf, EdgePlace.ul});

/// Tre angoli che girano passando dal buffer: l'unica memo è I M.
final _cornerCycle = cornersAt({
  CornerPlace.ulb: CornerPlace.ufl,
  CornerPlace.ufl: CornerPlace.urf,
  CornerPlace.urf: CornerPlace.ulb,
});

/// La distanza di edit tra [a] e [b] con l'algoritmo di Wagner-Fischer, per una
/// sola memo. Un `null` non è mai uguale a una lettera.
int _levenshtein(List<String?> a, List<String> b) {
  final table = [
    for (var i = 0; i <= a.length; i++) List<int>.filled(b.length + 1, 0),
  ];
  for (var i = 0; i <= a.length; i++) {
    table[i][0] = i;
  }
  for (var j = 0; j <= b.length; j++) {
    table[0][j] = j;
  }
  for (var i = 1; i <= a.length; i++) {
    for (var j = 1; j <= b.length; j++) {
      final same = a[i - 1] != null && a[i - 1] == b[j - 1];
      table[i][j] = min(
        min(table[i - 1][j] + 1, table[i][j - 1] + 1),
        table[i - 1][j - 1] + (same ? 0 : 1),
      );
    }
  }
  return table[a.length][b.length];
}

/// Una lettera dello schema, o ogni tanto un `null` (un tratto non
/// riconosciuto).
String? _randomLetter(Random random) {
  final letters = LetterScheme.speffz.letters;
  final pick = random.nextInt(letters.length + 3);
  return pick >= letters.length ? null : letters[pick];
}

/// Una lista di lettere dell'utente: o del tutto a caso, o una memo
/// plausibile con fino a tre modifiche (una lettera cambiata, tolta o
/// aggiunta).
List<String?> _randomObserved(Random random, List<List<String>> memos) {
  if (random.nextBool()) {
    final count = random.nextInt(memos.first.length + 4);
    return [for (var i = 0; i < count; i++) _randomLetter(random)];
  }
  final observed = <String?>[...memos[random.nextInt(memos.length)]];
  final changes = random.nextInt(4);
  for (var i = 0; i < changes; i++) {
    switch (random.nextInt(3)) {
      case 0:
        if (observed.isNotEmpty) {
          observed[random.nextInt(observed.length)] = _randomLetter(random);
        }
      case 1:
        if (observed.isNotEmpty) {
          observed.removeAt(random.nextInt(observed.length));
        }
      default:
        observed.insert(
          random.nextInt(observed.length + 1),
          _randomLetter(random),
        );
    }
  }
  return observed;
}

/// Controlla che [alignment] sia coerente con le lettere [observed]: ogni
/// lettera dell'utente compare una volta sola e in ordine, lo stesso per la
/// memo, e ogni passo dice le lettere che ci sono davvero.
void _expectConsistent(
  List<String?> observed,
  MemoAlignment alignment,
  String reason,
) {
  final observedIndexes = [
    for (final edit in alignment.edits)
      if (edit.observedIndex != null) edit.observedIndex!,
  ];
  final expectedIndexes = [
    for (final edit in alignment.edits)
      if (edit.expectedIndex != null) edit.expectedIndex!,
  ];
  expect(observedIndexes, [
    for (var i = 0; i < observed.length; i++) i,
  ], reason: reason);
  expect(expectedIndexes, [
    for (var i = 0; i < alignment.memo.length; i++) i,
  ], reason: reason);
  for (final edit in alignment.edits) {
    final observedIndex = edit.observedIndex;
    if (observedIndex != null) {
      expect(edit.observed, observed[observedIndex], reason: reason);
    }
    final expectedIndex = edit.expectedIndex;
    if (expectedIndex != null) {
      expect(edit.expected, alignment.memo[expectedIndex], reason: reason);
    }
  }
  expect(
    alignment.distance,
    _levenshtein(observed, alignment.memo),
    reason: reason,
  );
}

void main() {
  group('MemoAligner: lettere giuste', () {
    test('le lettere di una memo plausibile hanno distanza 0', () {
      final alignment = _alignEdges(stateAfter(tPermNotation), ['D']);

      expect(alignment.isExact, isTrue);
      expect(alignment.distance, 0);
      expect(alignment.memo, ['D']);
      expect(alignment.edits, [_match('D', 0, 0)]);
    });

    test('il cubo risolto senza lettere ha la memo vuota', () {
      final alignment = _alignEdges(CubeState.solved, []);

      expect(alignment.isExact, isTrue);
      expect(alignment.memo, isEmpty);
      expect(alignment.edits, isEmpty);
    });

    test('il cubo risolto con delle lettere le ha tutte in più', () {
      final alignment = _alignEdges(CubeState.solved, ['A', 'C']);

      expect(alignment.edits, [_extra('A', 0), _extra('C', 1)]);
      expect(alignment.distance, 2);
      expect(alignment.memo, isEmpty);
    });

    test("l'utente può aprire il ciclo con lo sticker che preferisce", () {
      final canonical = _alignEdges(_swapped, ['C', 'D', 'C']);
      final other = _alignEdges(_swapped, ['E', 'I', 'E']);

      expect(canonical.isExact, isTrue);
      expect(canonical.memo, ['C', 'D', 'C']);
      expect(other.isExact, isTrue);
      expect(other.memo, ['E', 'I', 'E']);
    });

    test('due spigoli capovolti: tutte le otto memo sono giuste', () {
      for (final memo in [
        ['C', 'I', 'D', 'E'],
        ['C', 'I', 'E', 'D'],
        ['D', 'E', 'C', 'I'],
        ['D', 'E', 'I', 'C'],
        ['E', 'D', 'C', 'I'],
        ['E', 'D', 'I', 'C'],
        ['I', 'C', 'D', 'E'],
        ['I', 'C', 'E', 'D'],
      ]) {
        final alignment = _alignEdges(_flippedPair, memo);

        expect(alignment.isExact, isTrue, reason: '$memo');
        expect(alignment.memo, memo);
      }
    });

    test('ogni memo plausibile è giusta, per spigoli e per angoli', () {
      final planner = speffzPlanner();
      final edgeState = smallEdgeStates()['due scambi separati']!;
      final cornerState = smallCornerStates()['due scambi separati']!;

      for (final memo in planner.plausibleEdgeMemos(edgeState)) {
        expect(_alignEdges(edgeState, memo).isExact, isTrue, reason: '$memo');
      }
      for (final memo in planner.plausibleCornerMemos(cornerState)) {
        expect(
          _alignCorners(cornerState, memo).isExact,
          isTrue,
          reason: '$memo',
        );
      }
    });

    test("vale per ogni orientazione, con le lettere dell'utente", () {
      for (final orientation in Orientation.all) {
        final planner = speffzPlanner(orientation);

        for (final memo in planner.plausibleEdgeMemos(_twoSwaps).take(6)) {
          final alignment = _alignEdges(_twoSwaps, memo, orientation);

          expect(alignment.isExact, isTrue, reason: '$orientation $memo');
        }
      }
    });
  });

  group('MemoAligner: errori sugli spigoli', () {
    test('una lettera mancata in fondo', () {
      final alignment = _alignEdges(_bufferCycle, ['D']);

      expect(alignment.edits, [_match('D', 0, 0), _missing('C', 1)]);
      expect(alignment.distance, 1);
      expect(alignment.memo, ['D', 'C']);
    });

    test("una lettera mancata all'inizio", () {
      final alignment = _alignEdges(_bufferCycle, ['C']);

      expect(alignment.edits, [_missing('D', 0), _match('C', 0, 1)]);
    });

    test('nessuna lettera: sono tutte mancanti', () {
      final alignment = _alignEdges(_bufferCycle, []);

      expect(alignment.edits, [_missing('D', 0), _missing('C', 1)]);
      expect(alignment.distance, 2);
    });

    test('una lettera in più in fondo', () {
      final alignment = _alignEdges(_bufferCycle, ['D', 'C', 'A']);

      expect(alignment.edits, [
        _match('D', 0, 0),
        _match('C', 1, 1),
        _extra('A', 2),
      ]);
    });

    test("una lettera in più all'inizio", () {
      final alignment = _alignEdges(_bufferCycle, ['K', 'D', 'C']);

      expect(alignment.edits, [
        _extra('K', 0),
        _match('D', 1, 0),
        _match('C', 2, 1),
      ]);
    });

    test('una lettera sbagliata', () {
      final alignment = _alignEdges(_bufferCycle, ['D', 'K']);

      expect(alignment.edits, [
        _match('D', 0, 0),
        _substitution('K', 'C', 1, 1),
      ]);
      expect(alignment.distance, 1);
    });

    test('due lettere scambiate sono due sostituzioni', () {
      final alignment = _alignEdges(_bufferCycle, ['C', 'D']);

      expect(alignment.edits, [
        _substitution('C', 'D', 0, 0),
        _substitution('D', 'C', 1, 1),
      ]);
      expect(alignment.distance, 2);
    });

    test('un tratto non riconosciuto prende il posto della lettera', () {
      final alignment = _alignEdges(_bufferCycle, ['D', null]);

      expect(alignment.edits, [_match('D', 0, 0), _unrecognized('C', 1, 1)]);
      expect(alignment.distance, 1);
      expect(alignment.isExact, isFalse);
    });

    test('due tratti non riconosciuti', () {
      final alignment = _alignEdges(_bufferCycle, [null, null]);

      expect(alignment.edits, [
        _unrecognized('D', 0, 0),
        _unrecognized('C', 1, 1),
      ]);
      expect(alignment.distance, 2);
    });

    test('un tratto non riconosciuto di troppo è una lettera in più', () {
      final alignment = _alignEdges(_bufferCycle, ['D', 'C', null]);

      expect(alignment.edits.last.kind, LetterEditKind.extra);
      expect(alignment.edits.last.observed, isNull);
      expect(alignment.edits.last.observedIndex, 2);
      expect(alignment.distance, 1);
    });

    test('una lettera del buffer non si abbina a nessuna lettera attesa', () {
      final alignment = _alignEdges(_bufferCycle, ['B', 'D', 'C']);

      expect(alignment.edits, [
        _extra('B', 0),
        _match('D', 1, 0),
        _match('C', 2, 1),
      ]);
    });

    test("l'errore è visto rispetto alla memo giusta più vicina", () {
      final alignment = _alignEdges(_swapped, ['C', 'X', 'C']);

      expect(alignment.memo, ['C', 'D', 'C']);
      expect(alignment.edits, [
        _match('C', 0, 0),
        _substitution('X', 'D', 1, 1),
        _match('C', 2, 2),
      ]);
    });

    test('con due scambi separati sceglie la memo che dà un solo errore', () {
      final alignment = _alignEdges(_twoSwaps, ['C', 'D', 'C', 'G', 'O', 'X']);

      expect(alignment.memo, ['C', 'D', 'C', 'G', 'O', 'G']);
      expect(alignment.distance, 1);
      expect(alignment.edits.last, _substitution('X', 'G', 5, 5));
    });

    test('a parità sono ammesse entrambe le aperture', () {
      final alignment = _alignEdges(_swapped, ['I', 'E']);

      expect(alignment.distance, 1);
      expect(
        alignment.memo,
        anyOf(equals(['I', 'E', 'I']), equals(['E', 'I', 'E'])),
      );
    });
  });

  group('MemoAligner: angoli', () {
    test('un 3-ciclo dal buffer: lettere giuste e sbagliate', () {
      expect(_alignCorners(_cornerCycle, ['I', 'M']).isExact, isTrue);
      expect(_alignCorners(_cornerCycle, ['I', 'Q']).edits, [
        _match('I', 0, 0),
        _substitution('Q', 'M', 1, 1),
      ]);
      expect(_alignCorners(_cornerCycle, ['I']).edits, [
        _match('I', 0, 0),
        _missing('M', 1),
      ]);
    });

    test('due angoli scambiati: ogni apertura è giusta', () {
      final state = cornersAt({
        CornerPlace.ufl: CornerPlace.ubr,
        CornerPlace.ubr: CornerPlace.ufl,
      });
      for (final memo in ['BDB', 'DBD', 'FNF', 'IQI', 'NFN', 'QIQ']) {
        final alignment = _alignCorners(state, memo.split(''));

        expect(alignment.isExact, isTrue, reason: memo);
      }
    });

    test('la T-perm: sei memo giuste e una con la lettera sbagliata', () {
      final state = stateAfter(tPermNotation);
      for (final memo in ['BCB', 'CBC', 'JNJ', 'MQM', 'NJN', 'QMQ']) {
        expect(_alignCorners(state, memo.split('')).isExact, isTrue);
      }

      final alignment = _alignCorners(state, ['J', 'N', 'K']);

      expect(alignment.memo, ['J', 'N', 'J']);
      expect(alignment.edits.last, _substitution('K', 'J', 2, 2));
    });

    test('due angoli girati: la prima e la ultima delle diciotto memo', () {
      final state = cornersAt(
        {},
        twists: {CornerPlace.urf: 1, CornerPlace.ufl: 2},
      );

      expect(_alignCorners(state, 'CJDI'.split('')).isExact, isTrue);
      expect(_alignCorners(state, 'MCIF'.split('')).isExact, isTrue);
    });
  });

  group('MemoAligner: contro la ricerca su tutte le memo', () {
    // Per ogni stato con poche memo: la distanza trovata è la più piccola
    // tra quelle di Wagner-Fischer con ognuna delle memo, e il confronto è
    // coerente. Le lettere dell'utente sono memo con qualche modifica o
    // sequenze del tutto a caso, anche con tratti non riconosciuti.
    for (final entry in smallEdgeStates().entries) {
      test('spigoli, ${entry.key}', () {
        final planner = speffzPlanner();
        final memos = planner.plausibleEdgeMemos(entry.value).toList();
        final random = Random(7);

        for (var round = 0; round < 60; round++) {
          final observed = _randomObserved(random, memos);
          final alignment = _alignEdges(entry.value, observed);
          final best = memos
              .map((memo) => _levenshtein(observed, memo))
              .reduce(min);
          final reason = 'lettere $observed, giro $round';

          expect(alignment.distance, best, reason: reason);
          expect(
            planner.isPlausibleEdgeMemo(entry.value, alignment.memo),
            isTrue,
            reason: reason,
          );
          _expectConsistent(observed, alignment, reason);
        }
      });
    }

    for (final entry in smallCornerStates().entries) {
      test('angoli, ${entry.key}', () {
        final planner = speffzPlanner();
        final memos = planner.plausibleCornerMemos(entry.value).toList();
        final random = Random(8);

        for (var round = 0; round < 60; round++) {
          final observed = _randomObserved(random, memos);
          final alignment = _alignCorners(entry.value, observed);
          final best = memos
              .map((memo) => _levenshtein(observed, memo))
              .reduce(min);
          final reason = 'lettere $observed, giro $round';

          expect(alignment.distance, best, reason: reason);
          expect(
            planner.isPlausibleCornerMemo(entry.value, alignment.memo),
            isTrue,
            reason: reason,
          );
          _expectConsistent(observed, alignment, reason);
        }
      });
    }
  });

  group('MemoAligner: casi estremi', () {
    test('tante lettere contro una memo di una lettera', () {
      final random = Random(9);
      final observed = <String?>[
        for (var i = 0; i < 40; i++) _randomLetter(random),
      ];

      final alignment = _alignEdges(stateAfter(tPermNotation), observed);

      expect(alignment.distance, _levenshtein(observed, ['D']));
      _expectConsistent(observed, alignment, 'quaranta lettere');
    });

    test('con tutti gli spigoli capovolti trova la memo canonica', () {
      // Sono più di 80 miliardi di memo, ma i punti da visitare sono circa
      // venticinquemila: il confronto non le elenca.
      final state = edgesAt({}, flipped: {for (var i = 0; i < 12; i++) i});
      final planner = speffzPlanner();
      final canonical = planner.edgeMemo(state);

      final alignment = _aligner.align(planner.edgeTrace(state), canonical);

      expect(alignment.isExact, isTrue);
      expect(alignment.memo, canonical);
    });

    test('con tutti gli spigoli capovolti due errori costano al più due', () {
      final state = edgesAt({}, flipped: {for (var i = 0; i < 12; i++) i});
      final planner = speffzPlanner();
      final observed = <String?>[...planner.edgeMemo(state)];
      observed[5] = 'A';
      observed.removeAt(12);

      final alignment = _aligner.align(planner.edgeTrace(state), observed);

      expect(alignment.distance, lessThanOrEqualTo(2));
      _expectConsistent(observed, alignment, 'capovolti con due errori');
    });

    test('lo stesso confronto dà sempre lo stesso risultato', () {
      final first = _alignEdges(_twoSwaps, ['C', 'X', 'C', 'G', 'K']);
      final second = _alignEdges(_twoSwaps, ['C', 'X', 'C', 'G', 'K']);

      expect(second.edits, first.edits);
    });

    test('i passi di un confronto non si possono modificare', () {
      final alignment = _alignEdges(_bufferCycle, ['D', 'C']);

      expect(() => alignment.edits.add(_extra('A', 2)), throwsUnsupportedError);
    });
  });
}
