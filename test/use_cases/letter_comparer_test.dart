import 'package:flutter_test/flutter_test.dart';

import 'package:blindsolveit/entities/cube_state.dart';
import 'package:blindsolveit/entities/letter_comparison.dart';
import 'package:blindsolveit/entities/letter_scheme.dart';
import 'package:blindsolveit/entities/orientation.dart';
import 'package:blindsolveit/entities/solve_analysis.dart';
import 'package:blindsolveit/use_cases/letter_comparer.dart';

import '../fixtures/entity_shortcuts.dart';
import '../fixtures/memo_states.dart';

/// I tratti di una solve scritti in breve, separati da spazi: `eF` è un blocco
/// di spigoli con la lettera F, `cG` uno di angoli con la lettera G, `P` la
/// parità e `?` un tratto non riconosciuto. Ogni tratto ha dieci mosse.
List<ExecutionSegment> _segments(String notation) {
  final segments = <ExecutionSegment>[];
  var start = 0;
  if (notation.isNotEmpty) {
    for (final token in notation.split(' ')) {
      final end = start + 10;
      segments.add(switch (token) {
        '?' => UnrecognizedStretch(start: start, end: end),
        'P' => RecognizedBlock(start: start, end: end, kind: BlockKind.parity),
        _ => RecognizedBlock(
          start: start,
          end: end,
          kind: token[0] == 'e' ? BlockKind.edge : BlockKind.corner,
          letter: token.substring(1),
        ),
      });
      start = end;
    }
  }
  return segments;
}

/// I tratti di una solve che esegue le lettere [edges], la parità se
/// [parity] e le lettere [corners], nell'ordine in cui si eseguono.
List<ExecutionSegment> _segmentsOf(
  List<String> edges,
  List<String> corners, {
  int parity = 0,
}) {
  return _segments(
    [
      for (final letter in edges) 'e$letter',
      for (var i = 0; i < parity; i++) 'P',
      for (final letter in corners) 'c$letter',
    ].join(' '),
  );
}

/// Le lettere osservate in breve: il posto del tratto e la lettera, con un
/// punto interrogativo per un tratto non riconosciuto.
List<String> _describe(List<ObservedLetter> letters) => [
  for (final item in letters) '${item.segmentIndex}${item.letter ?? '?'}',
];

/// Il tipo di ogni passo del confronto di [comparison].
List<LetterEditKind> _kinds(MemoComparison comparison) => [
  for (final edit in comparison.alignment.edits) edit.kind,
];

/// Un cubo con tre spigoli e tre angoli scambiati in un ciclo che passa dal
/// buffer: ha una sola memo plausibile per gli spigoli e una per gli angoli,
/// entrambe di due lettere, e non ha bisogno della parità.
CubeState _threeCycles() {
  return stateFromPieces(
    [
      for (var i = 0; i < 8; i++)
        switch (i) {
          CornerPlace.ulb => CornerPlace.ufl,
          CornerPlace.ufl => CornerPlace.urf,
          CornerPlace.urf => CornerPlace.ulb,
          _ => i,
        },
    ],
    List.filled(8, 0),
    [
      for (var i = 0; i < 12; i++)
        switch (i) {
          EdgePlace.ur => EdgePlace.ul,
          EdgePlace.ul => EdgePlace.uf,
          EdgePlace.uf => EdgePlace.ur,
          _ => i,
        },
    ],
    List.filled(12, 0),
  );
}

/// Un cubo con due spigoli scambiati e due angoli scambiati, tutti lontani dal
/// buffer: servono la parità, tre lettere di spigoli (quattro memo plausibili)
/// e tre di angoli (sei memo plausibili).
CubeState _swaps() {
  return stateFromPieces(
    [
      for (var i = 0; i < 8; i++)
        switch (i) {
          CornerPlace.ufl => CornerPlace.ubr,
          CornerPlace.ubr => CornerPlace.ufl,
          _ => i,
        },
    ],
    List.filled(8, 0),
    [
      for (var i = 0; i < 12; i++)
        switch (i) {
          EdgePlace.uf => EdgePlace.ul,
          EdgePlace.ul => EdgePlace.uf,
          _ => i,
        },
    ],
    List.filled(12, 0),
  );
}

void main() {
  const comparer = LetterComparer();

  group('LetterComparer.observe: blocchi riconosciuti', () {
    test('senza tratti non ci sono lettere', () {
      final letters = comparer.observe(
        const [],
        edgeLength: 3,
        cornerLength: 3,
      );

      expect(letters.edges, isEmpty);
      expect(letters.corners, isEmpty);
      expect(letters.parityBlocks, 0);
      expect(letters.unassigned, isEmpty);
    });

    test('ogni blocco è una lettera, con il posto del suo tratto', () {
      final letters = comparer.observe(
        _segments('eF eK cG cH'),
        edgeLength: 2,
        cornerLength: 2,
      );

      expect(_describe(letters.edges), ['0F', '1K']);
      expect(_describe(letters.corners), ['2G', '3H']);
      expect(letters.parityBlocks, 0);
      expect(letters.unassigned, isEmpty);
    });

    test('la parità si conta e non è una lettera', () {
      final letters = comparer.observe(
        _segments('eF P cG'),
        edgeLength: 1,
        cornerLength: 1,
      );

      expect(letters.parityBlocks, 1);
      expect(_describe(letters.edges), ['0F']);
      expect(_describe(letters.corners), ['2G']);
    });

    test('due blocchi di parità si contano tutti e due', () {
      final letters = comparer.observe(
        _segments('eF P P cG'),
        edgeLength: 1,
        cornerLength: 1,
      );

      expect(letters.parityBlocks, 2);
    });

    test('gli angoli prima degli spigoli restano angoli', () {
      final letters = comparer.observe(
        _segments('cG eF'),
        edgeLength: 1,
        cornerLength: 1,
      );

      expect(_describe(letters.edges), ['1F']);
      expect(_describe(letters.corners), ['0G']);
    });
  });

  group('LetterComparer.observe: tratti non riconosciuti', () {
    test('tra due spigoli è un posto degli spigoli', () {
      final letters = comparer.observe(
        _segments('eF ? eK'),
        edgeLength: 3,
        cornerLength: 0,
      );

      expect(_describe(letters.edges), ['0F', '1?', '2K']);
      expect(letters.corners, isEmpty);
      expect(letters.unassigned, isEmpty);
    });

    test('tra due angoli è un posto degli angoli', () {
      final letters = comparer.observe(
        _segments('cG ? cH'),
        edgeLength: 0,
        cornerLength: 3,
      );

      expect(letters.edges, isEmpty);
      expect(_describe(letters.corners), ['0G', '1?', '2H']);
      expect(letters.unassigned, isEmpty);
    });

    test('tra due blocchi vicini dello stesso tipo non conta chi manca', () {
      // Agli angoli non manca nessuna lettera e agli spigoli ne mancano
      // cinque: il tratto sta tra due angoli ed è comunque un angolo.
      final letters = comparer.observe(
        _segments('cG ? cH'),
        edgeLength: 5,
        cornerLength: 2,
      );

      expect(_describe(letters.corners), ['0G', '1?', '2H']);
      expect(letters.edges, isEmpty);
    });

    test('tra uno spigolo e un angolo va agli spigoli se ne mancano', () {
      final letters = comparer.observe(
        _segments('eF ? cG'),
        edgeLength: 2,
        cornerLength: 1,
      );

      expect(_describe(letters.edges), ['0F', '1?']);
      expect(_describe(letters.corners), ['2G']);
    });

    test('tra spigolo e angolo va agli angoli se gli spigoli sono finiti', () {
      final letters = comparer.observe(
        _segments('eF ? cG'),
        edgeLength: 1,
        cornerLength: 2,
      );

      expect(_describe(letters.edges), ['0F']);
      expect(_describe(letters.corners), ['1?', '2G']);
    });

    test('se mancano lettere a tutti e due va al tipo che precede', () {
      final letters = comparer.observe(
        _segments('eF ? cG'),
        edgeLength: 3,
        cornerLength: 3,
      );

      expect(_describe(letters.edges), ['0F', '1?']);
      expect(_describe(letters.corners), ['2G']);
    });

    test('la parità non conta come blocco vicino', () {
      final letters = comparer.observe(
        _segments('eF P ? cG'),
        edgeLength: 2,
        cornerLength: 1,
      );

      expect(letters.parityBlocks, 1);
      expect(_describe(letters.edges), ['0F', '2?']);
      expect(_describe(letters.corners), ['3G']);
    });

    test('in testa, prima di un blocco, va al tipo di quel blocco', () {
      final edges = comparer.observe(
        _segments('? eF'),
        edgeLength: 2,
        cornerLength: 0,
      );
      final corners = comparer.observe(
        _segments('? cG'),
        edgeLength: 0,
        cornerLength: 2,
      );

      expect(_describe(edges.edges), ['0?', '1F']);
      expect(_describe(corners.corners), ['0?', '1G']);
    });

    test('in coda, dopo un blocco, va al tipo di quel blocco se manca', () {
      final letters = comparer.observe(
        _segments('eF ?'),
        edgeLength: 2,
        cornerLength: 0,
      );

      expect(_describe(letters.edges), ['0F', '1?']);
      expect(letters.unassigned, isEmpty);
    });

    test('in coda, se non mancano lettere, non è di nessuno dei due', () {
      final letters = comparer.observe(
        _segments('eF ?'),
        edgeLength: 1,
        cornerLength: 0,
      );

      expect(_describe(letters.edges), ['0F']);
      expect(letters.corners, isEmpty);
      expect(letters.unassigned, [1]);
    });

    test('da solo non ha blocchi vicini e non è di nessuno dei due', () {
      final letters = comparer.observe(
        _segments('?'),
        edgeLength: 3,
        cornerLength: 3,
      );

      expect(letters.edges, isEmpty);
      expect(letters.corners, isEmpty);
      expect(letters.unassigned, [0]);
    });

    test('due tratti separati da un blocco si attribuiscono uno per uno', () {
      final letters = comparer.observe(
        _segments('eF ? eK ? eL'),
        edgeLength: 5,
        cornerLength: 0,
      );

      expect(_describe(letters.edges), ['0F', '1?', '2K', '3?', '4L']);
      expect(letters.unassigned, isEmpty);
    });

    test('i posti liberi finiscono: il tratto in più resta senza tipo', () {
      // Agli spigoli manca una lettera sola: la prende il primo tratto. Gli
      // angoli sono completi, quindi il secondo non è di nessuno dei due.
      final letters = comparer.observe(
        _segments('eF ? P ? cG'),
        edgeLength: 2,
        cornerLength: 1,
      );

      expect(letters.parityBlocks, 1);
      expect(_describe(letters.edges), ['0F', '1?']);
      expect(_describe(letters.corners), ['4G']);
      expect(letters.unassigned, [3]);
    });

    test('i blocchi riconosciuti non cambiano posto per un tratto vicino', () {
      final letters = comparer.observe(
        _segments('eF ? eK cG'),
        edgeLength: 3,
        cornerLength: 1,
      );

      expect(_describe(letters.edges), ['0F', '1?', '2K']);
      expect(_describe(letters.corners), ['3G']);
    });
  });

  group('LetterComparer.compare: stato con una sola memo', () {
    final planner = speffzPlanner();
    final state = _threeCycles();
    final edgeMemo = planner.edgeMemo(state);
    final cornerMemo = planner.cornerMemo(state);
    // Una lettera degli spigoli e una degli angoli che non sono nelle memo.
    final otherEdge = LetterScheme.speffz.letters.firstWhere(
      (letter) =>
          !edgeMemo.contains(letter) &&
          planner.setupMoves.edgeSetup(letter) != null,
    );

    LetterComparison compare(List<ExecutionSegment> segments) =>
        comparer.compare(planner: planner, state: state, segments: segments);

    test('lo stato di prova ha una memo di due lettere per tipo', () {
      expect(edgeMemo, hasLength(2));
      expect(cornerMemo, hasLength(2));
      expect(planner.plausibleEdgeMemos(state), hasLength(1));
      expect(planner.plausibleCornerMemos(state), hasLength(1));
      expect(planner.needsParity(state), isFalse);
    });

    test('le lettere della memo sono esatte', () {
      final result = compare(_segmentsOf(edgeMemo, cornerMemo));

      expect(result.isExact, isTrue);
      expect(result.edges.expected, edgeMemo);
      expect(result.corners.expected, cornerMemo);
      expect(result.edges.distance, 0);
      expect(result.corners.distance, 0);
      expect(result.parityExpected, isFalse);
      expect(result.parityPerformed, 0);
      expect(result.parityCorrect, isTrue);
      expect(result.unassigned, isEmpty);
    });

    test('le lettere osservate hanno il posto dei loro tratti', () {
      final result = compare(_segmentsOf(edgeMemo, cornerMemo));

      expect(_describe(result.edges.observed), [
        '0${edgeMemo[0]}',
        '1${edgeMemo[1]}',
      ]);
      expect(_describe(result.corners.observed), [
        '2${cornerMemo[0]}',
        '3${cornerMemo[1]}',
      ]);
    });

    test('uno spigolo sbagliato è una sostituzione', () {
      final result = compare(_segmentsOf([edgeMemo[0], otherEdge], cornerMemo));

      expect(result.isExact, isFalse);
      expect(result.edges.distance, 1);
      expect(_kinds(result.edges), [
        LetterEditKind.match,
        LetterEditKind.substitution,
      ]);
      expect(result.edges.expected, edgeMemo);
      expect(result.corners.isExact, isTrue);
    });

    test('uno spigolo in meno è una lettera mancante', () {
      final result = compare(_segmentsOf([edgeMemo[0]], cornerMemo));

      expect(result.isExact, isFalse);
      expect(_kinds(result.edges), [
        LetterEditKind.match,
        LetterEditKind.missing,
      ]);
      expect(result.edges.expected, edgeMemo);
      expect(result.corners.isExact, isTrue);
    });

    test('uno spigolo in più è una lettera in più', () {
      final result = compare(_segmentsOf([...edgeMemo, otherEdge], cornerMemo));

      expect(result.isExact, isFalse);
      expect(_kinds(result.edges), [
        LetterEditKind.match,
        LetterEditKind.match,
        LetterEditKind.extra,
      ]);
      expect(result.edges.expected, edgeMemo);
    });

    test('un angolo sbagliato è una sostituzione degli angoli', () {
      final otherCorner = LetterScheme.speffz.letters.firstWhere(
        (letter) =>
            !cornerMemo.contains(letter) &&
            planner.setupMoves.cornerSetup(letter) != null,
      );
      final result = compare(
        _segmentsOf(edgeMemo, [cornerMemo[0], otherCorner]),
      );

      expect(result.edges.isExact, isTrue);
      expect(result.corners.distance, 1);
      expect(_kinds(result.corners), [
        LetterEditKind.match,
        LetterEditKind.substitution,
      ]);
    });

    test('un tratto non riconosciuto occupa il posto di una lettera', () {
      final segments = _segments(
        'e${edgeMemo[0]} ? c${cornerMemo[0]} '
        'c${cornerMemo[1]}',
      );
      final result = compare(segments);

      expect(result.edges.distance, 1);
      expect(_kinds(result.edges), [
        LetterEditKind.match,
        LetterEditKind.unrecognized,
      ]);
      expect(result.edges.observed.last.isUnrecognized, isTrue);
      expect(result.corners.isExact, isTrue);
      expect(result.unassigned, isEmpty);
    });

    test('senza tratti tutte le lettere attese mancano', () {
      final result = compare(const []);

      expect(result.edges.observed, isEmpty);
      expect(result.corners.observed, isEmpty);
      expect(result.edges.distance, 2);
      expect(result.corners.distance, 2);
      expect(_kinds(result.edges), [
        LetterEditKind.missing,
        LetterEditKind.missing,
      ]);
      expect(result.edges.expected, edgeMemo);
      expect(result.corners.expected, cornerMemo);
      expect(result.isExact, isFalse);
    });

    test('la parità eseguita senza che serva è un errore', () {
      final result = compare(_segmentsOf(edgeMemo, cornerMemo, parity: 1));

      expect(result.parityExpected, isFalse);
      expect(result.parityPerformed, 1);
      expect(result.parityCorrect, isFalse);
      expect(result.edges.isExact, isTrue);
      expect(result.corners.isExact, isTrue);
      expect(result.isExact, isFalse);
    });

    test('un tratto senza tipo si riporta e non cambia le lettere', () {
      final segments = [
        ..._segmentsOf(edgeMemo, cornerMemo),
        const UnrecognizedStretch(start: 40, end: 50),
      ];
      final result = compare(segments);

      expect(result.unassigned, [4]);
      expect(result.edges.isExact, isTrue);
      expect(result.corners.isExact, isTrue);
      expect(result.isExact, isTrue);
    });
  });

  group('LetterComparer.compare: stato con parità e più memo', () {
    final planner = speffzPlanner();
    final state = _swaps();
    final edgeMemo = planner.edgeMemo(state);
    final cornerMemo = planner.cornerMemo(state);

    LetterComparison compare(List<ExecutionSegment> segments) =>
        comparer.compare(planner: planner, state: state, segments: segments);

    test('lo stato di prova ha tre lettere per tipo e serve la parità', () {
      expect(edgeMemo, hasLength(3));
      expect(cornerMemo, hasLength(3));
      expect(planner.plausibleEdgeMemos(state), hasLength(4));
      expect(planner.plausibleCornerMemos(state), hasLength(6));
      expect(planner.needsParity(state), isTrue);
    });

    test('con la parità eseguita le lettere della memo sono esatte', () {
      final result = compare(_segmentsOf(edgeMemo, cornerMemo, parity: 1));

      expect(result.parityExpected, isTrue);
      expect(result.parityPerformed, 1);
      expect(result.parityCorrect, isTrue);
      expect(result.isExact, isTrue);
    });

    test('senza la parità che serve non è esatto, con lettere giuste', () {
      final result = compare(_segmentsOf(edgeMemo, cornerMemo));

      expect(result.edges.isExact, isTrue);
      expect(result.corners.isExact, isTrue);
      expect(result.parityExpected, isTrue);
      expect(result.parityPerformed, 0);
      expect(result.parityCorrect, isFalse);
      expect(result.isExact, isFalse);
    });

    test('la parità eseguita due volte non è giusta', () {
      final result = compare(_segmentsOf(edgeMemo, cornerMemo, parity: 2));

      expect(result.parityPerformed, 2);
      expect(result.parityCorrect, isFalse);
    });

    test('ogni memo plausibile degli spigoli è esatta', () {
      for (final memo in planner.plausibleEdgeMemos(state)) {
        final result = compare(_segmentsOf(memo, cornerMemo, parity: 1));

        expect(result.isExact, isTrue, reason: '$memo');
        expect(result.edges.expected, memo);
      }
    });

    test('ogni memo plausibile degli angoli è esatta', () {
      for (final memo in planner.plausibleCornerMemos(state)) {
        final result = compare(_segmentsOf(edgeMemo, memo, parity: 1));

        expect(result.isExact, isTrue, reason: '$memo');
        expect(result.corners.expected, memo);
      }
    });

    test('una memo plausibile diversa da quella canonica è esatta', () {
      final other = planner
          .plausibleEdgeMemos(state)
          .firstWhere((memo) => memo.join() != edgeMemo.join());
      final result = compare(_segmentsOf(other, cornerMemo, parity: 1));

      expect(other, isNot(edgeMemo));
      expect(result.edges.expected, other);
      expect(result.edges.distance, 0);
    });

    test('una lettera in meno anche tra le memo alternative vale uno', () {
      final result = compare(
        _segmentsOf(edgeMemo.sublist(0, 2), cornerMemo, parity: 1),
      );

      expect(result.edges.distance, 1);
      expect(
        _kinds(result.edges).where((kind) => kind != LetterEditKind.match),
        [LetterEditKind.missing],
      );
    });
  });

  group('LetterComparer.compare: ogni orientazione', () {
    test(
      'la memo del pianificatore è esatta per ogni modo di tenere il cubo',
      () {
        final state = stateAfter("R U' F2 L D2 B' R2 U L'");

        for (final held in Orientation.all) {
          final planner = speffzPlanner(held);
          final edges = planner.edgeMemo(state);
          final corners = planner.cornerMemo(state);
          final parity = planner.needsParity(state) ? 1 : 0;
          final result = comparer.compare(
            planner: planner,
            state: state,
            segments: _segmentsOf(edges, corners, parity: parity),
          );

          expect(result.isExact, isTrue, reason: 'cubo tenuto come $held');
        }
      },
    );
  });
}
