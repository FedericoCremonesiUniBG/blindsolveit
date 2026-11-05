import 'dart:math';

import 'package:cuber/cuber.dart' show Cube;
import 'package:flutter_test/flutter_test.dart';

import 'package:blindsolveit/entities/cube_state.dart';
import 'package:blindsolveit/entities/kociemba_facelets.dart';
import 'package:blindsolveit/use_cases/random_state_generator.dart';

// Il generatore di stati casuali uniformi (card #46).
//
// Due tipi di prova. Con estrazioni date (un Random che segue un copione) lo
// stato atteso viene da un modello indipendente in Python, che ripete lo
// stesso algoritmo e ne controlla ogni stato con un solutore di Kociemba
// diverso da cuber: lo accetta solo se il cubo si può risolvere. Con un Random
// vero e un seme fisso si controllano le proprietà di un campione di 10000
// stati: validità, parità, orientamenti e frequenze, per ogni posizione.

/// Un [Random] che dà le estrazioni scelte dal test, nell'ordine, e annota i
/// limiti con cui sono state chieste.
class _ScriptedRandom implements Random {
  _ScriptedRandom(this._draws);

  final List<int> _draws;

  /// I limiti con cui è stato chiamato [nextInt], nell'ordine.
  final List<int> bounds = [];

  @override
  int nextInt(int max) {
    final value = _draws[bounds.length];
    bounds.add(max);
    if (value < 0 || value >= max) {
      throw RangeError('Estrazione $value fuori da 0..${max - 1}');
    }
    return value;
  }

  @override
  double nextDouble() => throw UnsupportedError('nextDouble non serve');

  @override
  bool nextBool() => throw UnsupportedError('nextBool non serve');
}

/// Un caso con estrazioni date: le estrazioni e lo stato che ne risulta.
typedef _Case = ({
  String name,
  List<int> draws,
  List<int> cp,
  List<int> co,
  List<int> ep,
  List<int> eo,
});

/// Casi con estrazioni date. L'ordine delle estrazioni è: mescolamento degli
/// angoli (limiti 8, 7, ..., 2), mescolamento degli spigoli (12, 11, ..., 2),
/// sette orientamenti di angolo (limite 3) e undici di spigolo (limite 2).
final _cases = <_Case>[
  (
    name: 'estrazioni tutte a zero: ogni pezzo scala di una posizione',
    draws: List.filled(36, 0),
    cp: [1, 2, 3, 4, 5, 6, 7, 0],
    co: [0, 0, 0, 0, 0, 0, 0, 0],
    ep: [1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 0],
    eo: [0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0],
  ),
  (
    name: 'estrazioni massime: permutazioni intatte, orientamenti 2 e 1',
    draws: [
      ...[7, 6, 5, 4, 3, 2, 1],
      ...[11, 10, 9, 8, 7, 6, 5, 4, 3, 2, 1],
      ...List.filled(7, 2),
      ...List.filled(11, 1),
    ],
    cp: [0, 1, 2, 3, 4, 5, 6, 7],
    co: [2, 2, 2, 2, 2, 2, 2, 1],
    ep: [0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11],
    eo: [1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1],
  ),
  (
    name: 'angoli dispari e spigoli pari: si scambiano i primi due spigoli',
    draws: [
      ...[6, 6, 5, 4, 3, 2, 1],
      ...[11, 10, 9, 8, 7, 6, 5, 4, 3, 2, 1],
      ...[1, 2, 0, 1, 2, 0, 1],
      ...[1, 0, 1, 0, 1, 0, 1, 0, 1, 0, 1],
    ],
    cp: [0, 1, 2, 3, 4, 5, 7, 6],
    co: [1, 2, 0, 1, 2, 0, 1, 2],
    ep: [1, 0, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11],
    eo: [1, 0, 1, 0, 1, 0, 1, 0, 1, 0, 1, 0],
  ),
  (
    name: 'angoli pari e spigoli dispari: si scambiano i primi due spigoli',
    draws: [
      ...[7, 6, 5, 4, 3, 2, 1],
      ...[10, 10, 9, 8, 7, 6, 5, 4, 3, 2, 1],
      ...List.filled(7, 2),
      ...List.filled(11, 0),
    ],
    cp: [0, 1, 2, 3, 4, 5, 6, 7],
    co: [2, 2, 2, 2, 2, 2, 2, 1],
    ep: [1, 0, 2, 3, 4, 5, 6, 7, 8, 9, 11, 10],
    eo: [0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0],
  ),
  (
    name: 'angoli e spigoli dispari: nessuna correzione',
    draws: [
      ...[6, 6, 5, 4, 3, 2, 1],
      ...[10, 10, 9, 8, 7, 6, 5, 4, 3, 2, 1],
      ...[0, 1, 2, 0, 1, 2, 0],
      ...List.filled(11, 1),
    ],
    cp: [0, 1, 2, 3, 4, 5, 7, 6],
    co: [0, 1, 2, 0, 1, 2, 0, 0],
    ep: [0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 11, 10],
    eo: [1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1],
  ),
  (
    name: 'estrazioni miste, parità già uguale',
    draws: [
      ...[3, 5, 0, 2, 1, 2, 0],
      ...[7, 2, 9, 0, 4, 1, 5, 3, 2, 0, 1],
      ...[1, 2, 2, 0, 1, 0, 2],
      ...[0, 1, 1, 0, 0, 1, 0, 1, 1, 0, 1],
    ],
    cp: [7, 6, 4, 1, 2, 0, 5, 3],
    co: [1, 2, 2, 0, 1, 0, 2, 1],
    ep: [11, 6, 8, 10, 3, 5, 1, 4, 0, 9, 2, 7],
    eo: [0, 1, 1, 0, 0, 1, 0, 1, 1, 0, 1, 0],
  ),
  (
    name: 'estrazioni miste, parità diversa: si scambiano i primi due spigoli',
    draws: [
      ...[3, 5, 0, 2, 1, 2, 1],
      ...[7, 2, 9, 0, 4, 1, 5, 3, 2, 0, 1],
      ...[1, 2, 2, 0, 1, 0, 2],
      ...[0, 1, 1, 0, 0, 1, 0, 1, 1, 0, 1],
    ],
    cp: [6, 7, 4, 1, 2, 0, 5, 3],
    co: [1, 2, 2, 0, 1, 0, 2, 1],
    ep: [6, 11, 8, 10, 3, 5, 1, 4, 0, 9, 2, 7],
    eo: [0, 1, 1, 0, 0, 1, 0, 1, 1, 0, 1, 0],
  ),
];

/// La stringa di 54 caratteri di Kociemba dello [state].
String _facelets(CubeState state) {
  return kociembaFacelets(
    cp: state.cornerPermutation,
    co: state.cornerOrientation,
    ep: state.edgePermutation,
    eo: state.edgeOrientation,
  );
}

/// Vero se la [permutation] è dispari: la differenza tra quanti elementi ha e
/// da quanti cicli è fatta è dispari.
bool _isOdd(List<int> permutation) {
  final seen = List.filled(permutation.length, false);
  var cycles = 0;
  for (var start = 0; start < permutation.length; start++) {
    if (seen[start]) continue;
    cycles++;
    for (var i = start; !seen[i]; i = permutation[i]) {
      seen[i] = true;
    }
  }
  return (permutation.length - cycles).isOdd;
}

/// Controlla che [count] sia vicino a quanto atteso in [total] stati quando
/// l'evento ha la [probability] data: la distanza ammessa è di sei deviazioni
/// standard. Il seme è fisso, quindi il risultato è sempre lo stesso; se il
/// controllo fallisce, il difetto è vero e non dovuto alla sfortuna.
void _expectFrequency(
  int count, {
  required int total,
  required double probability,
  required String reason,
}) {
  final expected = total * probability;
  final deviation = sqrt(total * probability * (1 - probability));
  expect(count, closeTo(expected, 6 * deviation), reason: reason);
}

void main() {
  group('con estrazioni date', () {
    test("chiede le estrazioni nell'ordine previsto", () {
      final random = _ScriptedRandom(List.filled(36, 0));

      RandomStateGenerator(random: random).generate();

      expect(random.bounds, [
        ...[8, 7, 6, 5, 4, 3, 2],
        ...[12, 11, 10, 9, 8, 7, 6, 5, 4, 3, 2],
        ...List.filled(7, 3),
        ...List.filled(11, 2),
      ]);
    });

    for (final c in _cases) {
      test(c.name, () {
        final random = _ScriptedRandom(c.draws);
        final generator = RandomStateGenerator(random: random);

        final state = generator.generate();

        expect(state.cornerPermutation, c.cp);
        expect(state.cornerOrientation, c.co);
        expect(state.edgePermutation, c.ep);
        expect(state.edgeOrientation, c.eo);
      });
    }
  });

  group('con un Random vero', () {
    const total = 10000;
    late final List<CubeState> sample;

    setUpAll(() {
      final generator = RandomStateGenerator(random: Random(46));
      sample = [for (var i = 0; i < total; i++) generator.generate()];
    });

    test('angoli e spigoli hanno sempre la stessa parità', () {
      final different = sample.where(
        (state) =>
            _isOdd(state.cornerPermutation) != _isOdd(state.edgePermutation),
      );

      expect(different, isEmpty);
    });

    test('le somme degli orientamenti sono multipli di 3 e di 2', () {
      final wrong = sample.where(
        (state) =>
            state.cornerOrientation.reduce((a, b) => a + b) % 3 != 0 ||
            state.edgeOrientation.reduce((a, b) => a + b) % 2 != 0,
      );

      expect(wrong, isEmpty);
    });

    test('la parità è pari in circa metà degli stati', () {
      final even = sample.where((s) => !_isOdd(s.cornerPermutation)).length;

      _expectFrequency(
        even,
        total: total,
        probability: 1 / 2,
        reason: 'stati con parità pari',
      );
    });

    test('ogni angolo ha ciascun orientamento in un terzo degli stati', () {
      for (var position = 0; position < 8; position++) {
        for (var twist = 0; twist < 3; twist++) {
          final count = sample
              .where((s) => s.cornerOrientation[position] == twist)
              .length;

          _expectFrequency(
            count,
            total: total,
            probability: 1 / 3,
            reason: 'angolo $position con orientamento $twist',
          );
        }
      }
    });

    test('ogni spigolo è capovolto in circa metà degli stati', () {
      for (var position = 0; position < 12; position++) {
        final count = sample
            .where((s) => s.edgeOrientation[position] == 1)
            .length;

        _expectFrequency(
          count,
          total: total,
          probability: 1 / 2,
          reason: 'spigolo $position capovolto',
        );
      }
    });

    test('ogni angolo sta in ogni posizione con la stessa frequenza', () {
      for (var position = 0; position < 8; position++) {
        for (var piece = 0; piece < 8; piece++) {
          final count = sample
              .where((s) => s.cornerPermutation[position] == piece)
              .length;

          _expectFrequency(
            count,
            total: total,
            probability: 1 / 8,
            reason: 'angolo $piece in posizione $position',
          );
        }
      }
    });

    test('ogni spigolo sta in ogni posizione con la stessa frequenza', () {
      for (var position = 0; position < 12; position++) {
        for (var piece = 0; piece < 12; piece++) {
          final count = sample
              .where((s) => s.edgePermutation[position] == piece)
              .length;

          _expectFrequency(
            count,
            total: total,
            probability: 1 / 12,
            reason: 'spigolo $piece in posizione $position',
          );
        }
      }
    });

    test('la stringa di 54 caratteri ha 9 sticker per faccia', () {
      for (final state in sample.take(500)) {
        final facelets = _facelets(state);

        expect(facelets, hasLength(54));
        for (final face in 'URFDLB'.split('')) {
          expect(facelets.split(face), hasLength(10), reason: facelets);
        }
        expect(
          [4, 13, 22, 31, 40, 49].map((i) => facelets[i]).join(),
          'URFDLB',
          reason: facelets,
        );
      }
    });

    test('cuber riconosce come validi gli stati generati', () {
      for (final state in sample.take(300)) {
        final cube = Cube.from(_facelets(state));

        expect(cube.isOk, isTrue, reason: '$state');
      }
    });

    test('cuber risolve gli stati generati', () {
      for (final state in sample.take(3)) {
        final cube = Cube.from(_facelets(state));

        final solution = cube.solve();

        expect(solution, isNotNull, reason: '$state');
        expect(solution!.algorithm.apply(cube).isSolved, isTrue);
      }
    }, timeout: const Timeout(Duration(minutes: 2)));
  });

  group('generatore', () {
    test('con lo stesso seme dà gli stessi stati', () {
      final first = RandomStateGenerator(random: Random(7));
      final second = RandomStateGenerator(random: Random(7));

      for (var i = 0; i < 5; i++) {
        expect(first.generate(), second.generate());
      }
    });

    test('due stati consecutivi sono diversi', () {
      final generator = RandomStateGenerator(random: Random(46));

      expect(generator.generate(), isNot(generator.generate()));
    });

    test('senza un Random dato ne usa uno proprio', () {
      final state = RandomStateGenerator().generate();

      expect(_isOdd(state.cornerPermutation), _isOdd(state.edgePermutation));
    });
  });
}
