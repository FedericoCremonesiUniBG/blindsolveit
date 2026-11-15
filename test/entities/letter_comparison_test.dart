import 'package:flutter_test/flutter_test.dart';

import 'package:blindsolveit/entities/letter_comparison.dart';

LetterEdit _match() {
  return LetterEdit(
    kind: LetterEditKind.match,
    observed: 'D',
    expected: 'D',
    observedIndex: 0,
    expectedIndex: 0,
  );
}

LetterEdit _substitution() {
  return LetterEdit(
    kind: LetterEditKind.substitution,
    observed: 'K',
    expected: 'C',
    observedIndex: 1,
    expectedIndex: 1,
  );
}

LetterEdit _unrecognized() {
  return LetterEdit(
    kind: LetterEditKind.unrecognized,
    expected: 'C',
    observedIndex: 1,
    expectedIndex: 1,
  );
}

LetterEdit _missing() {
  return LetterEdit(
    kind: LetterEditKind.missing,
    expected: 'C',
    expectedIndex: 1,
  );
}

LetterEdit _extra() {
  return LetterEdit(
    kind: LetterEditKind.extra,
    observed: 'A',
    observedIndex: 2,
  );
}

void main() {
  group('LetterEdit: i cinque tipi', () {
    test('una corrispondenza non è una differenza', () {
      expect(_match().kind, LetterEditKind.match);
      expect(_match().isDifference, isFalse);
    });

    test('gli altri quattro tipi sono differenze', () {
      for (final edit in [
        _substitution(),
        _unrecognized(),
        _missing(),
        _extra(),
      ]) {
        expect(edit.isDifference, isTrue, reason: '${edit.kind}');
      }
    });

    test('un tratto non riconosciuto di troppo è una lettera in più', () {
      final edit = LetterEdit(kind: LetterEditKind.extra, observedIndex: 3);

      expect(edit.observed, isNull);
      expect(edit.isDifference, isTrue);
    });
  });

  group('LetterEdit: campi che non vanno con il tipo', () {
    test('una corrispondenza vuole la stessa lettera due volte', () {
      expect(
        () => LetterEdit(
          kind: LetterEditKind.match,
          observed: 'D',
          expected: 'C',
          observedIndex: 0,
          expectedIndex: 0,
        ),
        throwsA(isA<AssertionError>()),
      );
    });

    test('una corrispondenza vuole i due posti', () {
      expect(
        () => LetterEdit(
          kind: LetterEditKind.match,
          observed: 'D',
          expected: 'D',
          observedIndex: 0,
        ),
        throwsA(isA<AssertionError>()),
      );
    });

    test('una sostituzione vuole due lettere diverse', () {
      expect(
        () => LetterEdit(
          kind: LetterEditKind.substitution,
          observed: 'D',
          expected: 'D',
          observedIndex: 0,
          expectedIndex: 0,
        ),
        throwsA(isA<AssertionError>()),
      );
    });

    test('un tratto non riconosciuto non ha la lettera osservata', () {
      expect(
        () => LetterEdit(
          kind: LetterEditKind.unrecognized,
          observed: 'D',
          expected: 'C',
          observedIndex: 0,
          expectedIndex: 0,
        ),
        throwsA(isA<AssertionError>()),
      );
    });

    test('una lettera mancante non ha un posto tra quelle osservate', () {
      expect(
        () => LetterEdit(
          kind: LetterEditKind.missing,
          expected: 'C',
          observedIndex: 0,
          expectedIndex: 1,
        ),
        throwsA(isA<AssertionError>()),
      );
    });

    test('una lettera in più non ha una lettera attesa', () {
      expect(
        () => LetterEdit(
          kind: LetterEditKind.extra,
          observed: 'A',
          expected: 'C',
          observedIndex: 2,
        ),
        throwsA(isA<AssertionError>()),
      );
    });
  });

  group('LetterEdit: uguaglianza', () {
    test('due passi con gli stessi campi sono uguali', () {
      expect(_substitution(), _substitution());
      expect(_substitution().hashCode, _substitution().hashCode);
    });

    test('passi con un campo diverso non sono uguali', () {
      expect(_substitution(), isNot(_unrecognized()));
      expect(_missing(), isNot(_extra()));
      expect(
        _match(),
        isNot(
          LetterEdit(
            kind: LetterEditKind.match,
            observed: 'D',
            expected: 'D',
            observedIndex: 1,
            expectedIndex: 0,
          ),
        ),
      );
    });

    test('toString dice il tipo e le lettere', () {
      expect(
        _substitution().toString(),
        'LetterEdit(substitution, observed: K, expected: C)',
      );
    });
  });

  group('MemoAlignment', () {
    test('senza passi: memo vuota, distanza 0, giusta', () {
      final alignment = MemoAlignment(const []);

      expect(alignment.edits, isEmpty);
      expect(alignment.memo, isEmpty);
      expect(alignment.distance, 0);
      expect(alignment.isExact, isTrue);
    });

    test('la memo è fatta delle lettere attese, in ordine', () {
      final alignment = MemoAlignment([_match(), _extra(), _substitution()]);

      expect(alignment.memo, ['D', 'C']);
    });

    test('la distanza conta i passi che non sono corrispondenze', () {
      final alignment = MemoAlignment([
        _match(),
        _substitution(),
        _missing(),
        _extra(),
        _unrecognized(),
      ]);

      expect(alignment.distance, 4);
      expect(alignment.isExact, isFalse);
    });

    test('con sole corrispondenze la distanza è 0', () {
      final alignment = MemoAlignment([_match()]);

      expect(alignment.distance, 0);
      expect(alignment.isExact, isTrue);
    });

    test('i passi sono una copia che non si può modificare', () {
      final source = [_match()];
      final alignment = MemoAlignment(source);
      source.add(_extra());

      expect(alignment.edits, hasLength(1));
      expect(() => alignment.edits.add(_extra()), throwsUnsupportedError);
    });

    test('toString dice distanza e memo', () {
      final alignment = MemoAlignment([_match(), _missing()]);

      expect(alignment.toString(), 'MemoAlignment(distance: 1, memo: [D, C])');
    });
  });

  group('ObservedLetter', () {
    test('con la lettera è una lettera eseguita', () {
      const item = ObservedLetter(segmentIndex: 3, letter: 'F');

      expect(item.segmentIndex, 3);
      expect(item.letter, 'F');
      expect(item.isUnrecognized, isFalse);
    });

    test('senza lettera è un tratto non riconosciuto', () {
      const item = ObservedLetter(segmentIndex: 1);

      expect(item.letter, isNull);
      expect(item.isUnrecognized, isTrue);
    });

    test('due lettere sono uguali se hanno stesso posto e stessa lettera', () {
      const item = ObservedLetter(segmentIndex: 2, letter: 'K');

      expect(item, const ObservedLetter(segmentIndex: 2, letter: 'K'));
      expect(
        item.hashCode,
        const ObservedLetter(segmentIndex: 2, letter: 'K').hashCode,
      );
      expect(item, isNot(const ObservedLetter(segmentIndex: 3, letter: 'K')));
      expect(item, isNot(const ObservedLetter(segmentIndex: 2, letter: 'L')));
      expect(item, isNot(const ObservedLetter(segmentIndex: 2)));
    });

    test('toString mostra posto e lettera, o un punto interrogativo', () {
      expect(
        const ObservedLetter(segmentIndex: 2, letter: 'K').toString(),
        'ObservedLetter(#2, K)',
      );
      expect(
        const ObservedLetter(segmentIndex: 4).toString(),
        'ObservedLetter(#4, ?)',
      );
    });
  });

  group('ObservedLetters', () {
    test('senza parità né tratti non attribuiti i valori sono vuoti', () {
      final letters = ObservedLetters(edges: const [], corners: const []);

      expect(letters.edges, isEmpty);
      expect(letters.corners, isEmpty);
      expect(letters.parityBlocks, 0);
      expect(letters.unassigned, isEmpty);
    });

    test('conserva spigoli, angoli, parità e tratti non attribuiti', () {
      final letters = ObservedLetters(
        edges: const [ObservedLetter(segmentIndex: 0, letter: 'F')],
        corners: const [ObservedLetter(segmentIndex: 2, letter: 'G')],
        parityBlocks: 1,
        unassigned: const [3],
      );

      expect(letters.edges.single.letter, 'F');
      expect(letters.corners.single.letter, 'G');
      expect(letters.parityBlocks, 1);
      expect(letters.unassigned, [3]);
    });

    test('le liste sono una copia che non si può modificare', () {
      final edges = [const ObservedLetter(segmentIndex: 0, letter: 'F')];
      final unassigned = [4];
      final letters = ObservedLetters(
        edges: edges,
        corners: const [],
        unassigned: unassigned,
      );
      edges.add(const ObservedLetter(segmentIndex: 1, letter: 'K'));
      unassigned.add(5);

      expect(letters.edges, hasLength(1));
      expect(letters.unassigned, [4]);
      expect(
        () => letters.edges.add(const ObservedLetter(segmentIndex: 9)),
        throwsUnsupportedError,
      );
      expect(
        () => letters.corners.add(const ObservedLetter(segmentIndex: 9)),
        throwsUnsupportedError,
      );
      expect(() => letters.unassigned.add(9), throwsUnsupportedError);
    });
  });

  group('MemoComparison', () {
    test('conserva le lettere osservate e il confronto', () {
      final alignment = MemoAlignment([_match(), _substitution()]);
      final comparison = MemoComparison(
        observed: const [
          ObservedLetter(segmentIndex: 0, letter: 'D'),
          ObservedLetter(segmentIndex: 1, letter: 'K'),
        ],
        alignment: alignment,
      );

      expect(comparison.observed.map((item) => item.letter), ['D', 'K']);
      expect(comparison.alignment, same(alignment));
    });

    test('memo attesa, distanza e correttezza vengono dal confronto', () {
      final comparison = MemoComparison(
        observed: const [
          ObservedLetter(segmentIndex: 0, letter: 'D'),
          ObservedLetter(segmentIndex: 1, letter: 'K'),
        ],
        alignment: MemoAlignment([_match(), _substitution()]),
      );

      expect(comparison.expected, ['D', 'C']);
      expect(comparison.distance, 1);
      expect(comparison.isExact, isFalse);
    });

    test('con lettere tutte giuste la distanza è 0 ed è esatto', () {
      final comparison = MemoComparison(
        observed: const [ObservedLetter(segmentIndex: 0, letter: 'D')],
        alignment: MemoAlignment([_match()]),
      );

      expect(comparison.distance, 0);
      expect(comparison.isExact, isTrue);
    });

    test('senza lettere osservate le attese risultano mancanti', () {
      final comparison = MemoComparison(
        observed: const [],
        alignment: MemoAlignment([_missing()]),
      );

      expect(comparison.observed, isEmpty);
      expect(comparison.expected, ['C']);
      expect(comparison.distance, 1);
    });

    test('la lista delle lettere osservate non si può modificare', () {
      final observed = [const ObservedLetter(segmentIndex: 0, letter: 'D')];
      final comparison = MemoComparison(
        observed: observed,
        alignment: MemoAlignment([_match()]),
      );
      observed.add(const ObservedLetter(segmentIndex: 1, letter: 'K'));

      expect(comparison.observed, hasLength(1));
      expect(
        () => comparison.observed.add(const ObservedLetter(segmentIndex: 9)),
        throwsUnsupportedError,
      );
    });

    test('il confronto deve riguardare tutte le lettere osservate', () {
      expect(
        () => MemoComparison(
          observed: const [
            ObservedLetter(segmentIndex: 0, letter: 'D'),
            ObservedLetter(segmentIndex: 1, letter: 'K'),
          ],
          alignment: MemoAlignment([_match()]),
        ),
        throwsA(isA<AssertionError>()),
      );
    });

    test('toString dice distanza e memo attesa', () {
      final comparison = MemoComparison(
        observed: const [ObservedLetter(segmentIndex: 0, letter: 'D')],
        alignment: MemoAlignment([_match(), _missing()]),
      );

      expect(comparison.toString(), 'MemoComparison(distance: 1, [D, C])');
    });
  });

  group('LetterComparison', () {
    MemoComparison exact() => MemoComparison(
      observed: const [ObservedLetter(segmentIndex: 0, letter: 'D')],
      alignment: MemoAlignment([_match()]),
    );

    MemoComparison wrong() => MemoComparison(
      observed: const [ObservedLetter(segmentIndex: 0, letter: 'K')],
      alignment: MemoAlignment([_substitution()]),
    );

    LetterComparison comparison({
      MemoComparison? edges,
      MemoComparison? corners,
      bool parityExpected = false,
      int parityPerformed = 0,
      List<int> unassigned = const [],
    }) => LetterComparison(
      edges: edges ?? exact(),
      corners: corners ?? exact(),
      parityExpected: parityExpected,
      parityPerformed: parityPerformed,
      unassigned: unassigned,
    );

    test('con tutto giusto è esatto', () {
      expect(comparison().isExact, isTrue);
      expect(comparison().parityCorrect, isTrue);
    });

    test('una sola lettera sbagliata negli spigoli lo rende inesatto', () {
      expect(comparison(edges: wrong()).isExact, isFalse);
    });

    test('una sola lettera sbagliata negli angoli lo rende inesatto', () {
      expect(comparison(corners: wrong()).isExact, isFalse);
    });

    test('la parità serve ed è presente: è corretta', () {
      final result = comparison(parityExpected: true, parityPerformed: 1);

      expect(result.parityCorrect, isTrue);
      expect(result.isExact, isTrue);
    });

    test('la parità serve e manca: non è corretta', () {
      final result = comparison(parityExpected: true);

      expect(result.parityCorrect, isFalse);
      expect(result.isExact, isFalse);
    });

    test('la parità non serve ed è presente: non è corretta', () {
      final result = comparison(parityPerformed: 1);

      expect(result.parityCorrect, isFalse);
      expect(result.isExact, isFalse);
    });

    test('due parità non vanno bene nemmeno quando serve', () {
      final result = comparison(parityExpected: true, parityPerformed: 2);

      expect(result.parityCorrect, isFalse);
    });

    test('i tratti non attribuiti non tolgono la correttezza', () {
      final result = comparison(unassigned: const [4]);

      expect(result.unassigned, [4]);
      expect(result.isExact, isTrue);
    });

    test('i tratti non attribuiti sono una copia non modificabile', () {
      final unassigned = [4];
      final result = comparison(unassigned: unassigned);
      unassigned.add(5);

      expect(result.unassigned, [4]);
      expect(() => result.unassigned.add(9), throwsUnsupportedError);
    });

    test('conserva spigoli e angoli', () {
      final edges = wrong();
      final corners = exact();
      final result = comparison(edges: edges, corners: corners);

      expect(result.edges, same(edges));
      expect(result.corners, same(corners));
    });

    test('toString dice le distanze e la parità', () {
      expect(
        comparison(edges: wrong()).toString(),
        'LetterComparison(spigoli: 1, angoli: 0, parità: ok)',
      );
      expect(
        comparison(parityExpected: true).toString(),
        'LetterComparison(spigoli: 0, angoli: 0, parità: no)',
      );
    });
  });
}
