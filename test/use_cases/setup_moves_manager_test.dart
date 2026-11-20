import 'package:flutter_test/flutter_test.dart';

import 'package:blindsolveit/entities/letter_scheme.dart';
import 'package:blindsolveit/entities/move.dart';
import 'package:blindsolveit/entities/setup_algorithm.dart';
import 'package:blindsolveit/entities/setup_moves_entry.dart';
import 'package:blindsolveit/entities/written_move.dart';
import 'package:blindsolveit/use_cases/old_pochmann_defaults.dart';
import 'package:blindsolveit/use_cases/setup_moves_manager.dart';

import '../fixtures/move_text.dart';

/// Le setup moves degli spigoli (schema Speffz, buffer B): per ogni lettera
/// il setup che porta lo sticker nel bersaglio D. Sono quelle date da
/// Federico (05/11/2026) e ogni riga è stata verificata con un modello fisico
/// del cubo in Python: setup, T-perm e annullamento scambiano solo il buffer
/// con la lettera, più l'effetto fisso della T-perm sugli angoli, e i centri
/// tornano a posto. B e M non hanno setup: sono i due sticker del buffer. D
/// sta già nel bersaglio, quindi il setup è vuoto.
const _edgeSetups = <(String, String)>[
  ('A', "Lw2 D' L2"),
  ('C', 'Lw2 D L2'),
  ('D', ''),
  ('E', "L Dw' L"),
  ('F', "Dw' L"),
  ('G', "L' Dw' L"),
  ('H', "Dw L'"),
  ('I', "Lw D' L2"),
  ('J', 'Dw2 L'),
  ('K', 'Lw D L2'),
  ('L', "L'"),
  ('N', 'Dw L'),
  ('O', "D2 L' Dw' L"),
  ('P', "Dw' L'"),
  ('Q', "Lw' D L2"),
  ('R', 'L'),
  ('S', "Lw' D' L2"),
  ('T', "Dw2 L'"),
  ('U', "D' L2"),
  ('V', 'D2 L2'),
  ('W', 'D L2'),
  ('X', 'L2'),
];

/// Le setup moves degli angoli (schema Speffz, buffer E): per ogni lettera
/// il setup che porta lo sticker nel bersaglio V. Stessa origine e stessa
/// verifica di quelle degli spigoli, con la Y-perm ridotta. A, E e R non hanno
/// setup: sono i tre sticker del buffer. V sta già nel bersaglio.
const _cornerSetups = <(String, String)>[
  ('B', 'R2'),
  ('C', 'F2 D'),
  ('D', 'F2'),
  ('F', "F' D"),
  ('G', "F'"),
  ('H', "D' R"),
  ('I', "F R'"),
  ('J', "R'"),
  ('K', "F' R'"),
  ('L', "F2 R'"),
  ('M', 'F'),
  ('N', "R' F"),
  ('O', 'R2 F'),
  ('P', 'R F'),
  ('Q', "R D'"),
  ('S', "D F'"),
  ('T', 'R'),
  ('U', 'D'),
  ('V', ''),
  ('W', "D'"),
  ('X', 'D2'),
];

/// Gli algoritmi, tutti verificati con lo stesso modello fisico. La Y-perm è
/// senza la prima e l'ultima mossa; la Ra-perm scambia gli angoli UBR e URF e
/// gli spigoli UB e UL.
const _yPerm = "R U' R' U' R U R' F' R U R' U' R' F R";
const _raPerm = "R U' R' U' R U R D R' U' R D' R' U2 R' U'";
const _raPermOther = "R U R' F' R U2 R' U2 R' F R U R U2 R' U'";

/// L'algoritmo di parità di Federico: 18 mosse, con l'effetto della Ra-perm.
const _federicoParity = "R U' R' U' R U R' U R' D' R U' R' D R2 U R' U'";

/// La Jb-perm: scambia il buffer con lo spigolo C senza setup, con lo stesso
/// effetto fisso della T-perm. Le due Ja-perm fanno lo stesso con lo spigolo A.
const _jbPerm = "R U R' F' R U R' U' R' F R2 U' R' U'";
const _jaPermWithRotation = "x R2 F R F' R U2 r' U r U2 x'";
const _jaPermOther = "U' R' U L' U2 R U' R' U2 R L";

SetupMovesManager _manager() => SetupMovesManager();

/// Le lettere dello schema Speffz.
final _letters = LetterScheme.speffz.letters;

void main() {
  group('SetupMovesManager.edgeSetup', () {
    for (final (letter, notation) in _edgeSetups) {
      test('lo spigolo $letter: "$notation"', () {
        expect(_manager().edgeSetup(letter)!.toString(), notation);
      });
    }

    test('il setup della lettera D è vuoto', () {
      expect(_manager().edgeSetup('D')!.isEmpty, isTrue);
    });

    test('le mosse wide si salvano come wide', () {
      final manager = _manager();
      expect(
        manager.edgeSetup('A')!.moves.first,
        const WideMove(Face.left, Turn.half),
      );
      expect(
        manager.edgeSetup('N')!.moves.first,
        const WideMove(Face.down, Turn.clockwise),
      );
      expect(
        manager.edgeSetup('Q')!.moves.first,
        const WideMove(Face.left, Turn.counterclockwise),
      );
    });

    test('B e M, gli sticker del buffer, non hanno setup', () {
      expect(_manager().edgeSetup('B'), isNull);
      expect(_manager().edgeSetup('M'), isNull);
    });

    test('hanno setup 22 lettere su 24, le altre sono quelle del buffer', () {
      final manager = _manager();
      final without = [
        for (final letter in _letters)
          if (manager.edgeSetup(letter) == null) letter,
      ];
      expect(without, ['B', 'M']);
      expect(_edgeSetups, hasLength(22));
    });

    test('una lettera che non è nello schema lancia ArgumentError', () {
      expect(() => _manager().edgeSetup('Z'), throwsArgumentError);
      expect(() => _manager().edgeSetup('a'), throwsArgumentError);
      expect(() => _manager().edgeSetup(''), throwsArgumentError);
    });
  });

  group('SetupMovesManager.cornerSetup', () {
    for (final (letter, notation) in _cornerSetups) {
      test('l\'angolo $letter: "$notation"', () {
        expect(_manager().cornerSetup(letter)!.toString(), notation);
      });
    }

    test('il setup della lettera V è vuoto', () {
      expect(_manager().cornerSetup('V')!.isEmpty, isTrue);
    });

    test('A, E e R, gli sticker del buffer, non hanno setup', () {
      expect(_manager().cornerSetup('A'), isNull);
      expect(_manager().cornerSetup('E'), isNull);
      expect(_manager().cornerSetup('R'), isNull);
    });

    test('hanno setup 21 lettere su 24, le altre sono quelle del buffer', () {
      final manager = _manager();
      final without = [
        for (final letter in _letters)
          if (manager.cornerSetup(letter) == null) letter,
      ];
      expect(without, ['A', 'E', 'R']);
      expect(_cornerSetups, hasLength(21));
    });

    test('una lettera che non è nello schema lancia ArgumentError', () {
      expect(() => _manager().cornerSetup('Z'), throwsArgumentError);
      expect(() => _manager().cornerSetup(''), throwsArgumentError);
    });
  });

  group('SetupMovesManager: spigoli e angoli hanno tabelle diverse', () {
    test('la stessa lettera ha setup diverso per spigolo e angolo', () {
      final manager = _manager();
      expect(manager.edgeSetup('C')!.toString(), 'Lw2 D L2');
      expect(manager.cornerSetup('C')!.toString(), 'F2 D');
      expect(manager.edgeSetup('B'), isNull);
      expect(manager.cornerSetup('B')!.toString(), 'R2');
    });
  });

  group('SetupMovesManager: annullamento del setup', () {
    test('l\'inversa di un setup è il suo annullamento', () {
      final manager = _manager();
      expect(manager.edgeSetup('O')!.inverse.toString(), "L' Dw L D2");
      expect(manager.edgeSetup('A')!.inverse.toString(), 'L2 D Lw2');
      expect(manager.edgeSetup('S')!.inverse.toString(), 'L2 D Lw');
      expect(manager.cornerSetup('H')!.inverse.toString(), "R' D");
    });
  });

  group('SetupMovesManager: algoritmi', () {
    test('gli spigoli si scambiano con la T-perm', () {
      expect(_manager().edgeAlgorithm, SetupAlgorithm.parse(tPermNotation));
    });

    test('gli angoli si scambiano con la Y-perm ridotta', () {
      expect(_manager().cornerAlgorithm, SetupAlgorithm.parse(_yPerm));
    });

    test('la parità è la Ra-perm', () {
      expect(_manager().parityAlgorithm, SetupAlgorithm.parse(_raPerm));
    });

    test("gli algoritmi di parità sono due Ra-perm e quella di Federico", () {
      expect(_manager().parityAlgorithms, [
        SetupAlgorithm.parse(_raPerm),
        SetupAlgorithm.parse(_raPermOther),
        SetupAlgorithm.parse(_federicoParity),
      ]);
      expect(_manager().parityAlgorithms.first, _manager().parityAlgorithm);
    });

    test('lo spigolo C ha la Jb-perm senza setup', () {
      expect(_manager().edgeShortcuts('C'), [SetupAlgorithm.parse(_jbPerm)]);
    });

    test('lo spigolo A ha le due Ja-perm, nell\'ordine in cui sono date', () {
      final shortcuts = _manager().edgeShortcuts('A');
      expect(shortcuts, [
        SetupAlgorithm.parse(_jaPermWithRotation),
        SetupAlgorithm.parse(_jaPermOther),
      ]);
      // La lettera minuscola della wide si salva con la w.
      expect(shortcuts.first.toString(), contains("Rw'"));
    });

    test('le altre lettere non hanno scorciatoie', () {
      final manager = _manager();
      for (final letter in _letters) {
        if (letter != 'A' && letter != 'C') {
          expect(manager.edgeShortcuts(letter), isEmpty, reason: letter);
        }
      }
    });

    test('una lettera che non è nello schema lancia ArgumentError', () {
      expect(() => _manager().edgeShortcuts('Z'), throwsArgumentError);
    });

    test('le liste di algoritmi non si possono modificare', () {
      final manager = _manager();
      expect(
        () => manager.parityAlgorithms.add(SetupAlgorithm.parse('R')),
        throwsUnsupportedError,
      );
      expect(
        () => manager.edgeShortcuts('A').add(SetupAlgorithm.parse('R')),
        throwsUnsupportedError,
      );
    });
  });

  group('SetupMovesManager: schema di lettere', () {
    test('lo schema Speffz dato è lo stesso del default', () {
      final withScheme = SetupMovesManager(scheme: LetterScheme.speffz);
      for (final letter in _letters) {
        expect(withScheme.edgeSetup(letter), _manager().edgeSetup(letter));
        expect(withScheme.cornerSetup(letter), _manager().cornerSetup(letter));
      }
    });
  });

  group("SetupMovesManager: dati dell'utente", () {
    SetupAlgorithm alg(String notation) => SetupAlgorithm.parse(notation);

    test('senza dati si usano quelli di default', () {
      expect(_manager().data, defaultSetupMovesData);
    });

    test('i dati di default hanno tutte le voci del metodo', () {
      // 22 setup di spigoli, 21 di angoli, 3 scorciatoie (due per A, una per
      // C), 2 algoritmi di scambio e 3 di parità.
      expect(defaultSetupMovesData.entries, hasLength(51));
      expect(
        defaultSetupMovesData.algorithmOf(const SetupMovesEntry.edgeSetup('A')),
        alg(defaultEdgeSetups['A']!),
      );
      expect(
        defaultSetupMovesData.algorithmOf(
          const SetupMovesEntry.parityAlgorithm(2),
        ),
        alg(defaultParityAlgorithms[2]),
      );
    });

    test('il gestore dà i dati con cui è costruito', () {
      final data = defaultSetupMovesData.replaced(
        const SetupMovesEntry.edgeSetup('K'),
        alg('L2 D'),
      );

      expect(SetupMovesManager(data: data).data, data);
    });

    test('un setup di spigolo cambiato si legge, gli altri no', () {
      final data = defaultSetupMovesData.replaced(
        const SetupMovesEntry.edgeSetup('K'),
        alg('L2 D'),
      );
      final manager = SetupMovesManager(data: data);

      expect(manager.edgeSetup('K'), alg('L2 D'));
      expect(manager.edgeSetup('L'), _manager().edgeSetup('L'));
      expect(manager.cornerSetup('K'), _manager().cornerSetup('K'));
    });

    test('un setup di angolo cambiato si legge, gli altri no', () {
      final data = defaultSetupMovesData.replaced(
        const SetupMovesEntry.cornerSetup('G'),
        alg("F' D D'"),
      );
      final manager = SetupMovesManager(data: data);

      expect(manager.cornerSetup('G'), alg("F' D D'"));
      expect(manager.cornerSetup('H'), _manager().cornerSetup('H'));
      expect(manager.edgeSetup('G'), _manager().edgeSetup('G'));
    });

    test('gli algoritmi cambiati si leggono', () {
      final data = defaultSetupMovesData
          .replaced(const SetupMovesEntry.edgeAlgorithm(), alg('R U R'))
          .replaced(const SetupMovesEntry.cornerAlgorithm(), alg('F R F'))
          .replaced(const SetupMovesEntry.parityAlgorithm(1), alg('R U2 R'))
          .replaced(const SetupMovesEntry.edgeShortcut('C', 0), alg('U R U'));
      final manager = SetupMovesManager(data: data);

      expect(manager.edgeAlgorithm, alg('R U R'));
      expect(manager.cornerAlgorithm, alg('F R F'));
      expect(manager.parityAlgorithms[1], alg('R U2 R'));
      expect(manager.parityAlgorithms[0], _manager().parityAlgorithm);
      expect(manager.edgeShortcuts('C'), [alg('U R U')]);
      expect(manager.edgeShortcuts('A'), _manager().edgeShortcuts('A'));
    });

    test('lo schema Speffz dato legge le lettere dei dati', () {
      // I dati si salvano con le lettere di Speffz; il gestore le cerca per
      // sticker, quindi con lo schema di Speffz la lettera dà il setup dei
      // dati.
      final data = defaultSetupMovesData.replaced(
        const SetupMovesEntry.edgeSetup('X'),
        alg("L2 L' L"),
      );
      final manager = SetupMovesManager(
        scheme: LetterScheme.speffz,
        data: data,
      );

      expect(manager.edgeSetup('X'), alg("L2 L' L"));
    });
  });
}
