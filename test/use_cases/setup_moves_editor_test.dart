import 'package:flutter_test/flutter_test.dart';

import 'package:blindsolveit/entities/letter_scheme.dart';
import 'package:blindsolveit/entities/setup_moves_data.dart';
import 'package:blindsolveit/entities/setup_moves_entry.dart';
import 'package:blindsolveit/use_cases/old_pochmann_defaults.dart';
import 'package:blindsolveit/use_cases/setup_moves_editor.dart';
import 'package:blindsolveit/use_cases/setup_moves_preference.dart';

/// Una voce di ogni tipo, per le prove che valgono per tutti.
const _edgeSetup = SetupMovesEntry.edgeSetup('L');
const _cornerSetup = SetupMovesEntry.cornerSetup('B');
const _edgeTarget = SetupMovesEntry.edgeSetup('D');
const _cornerTarget = SetupMovesEntry.cornerSetup('V');

/// Le lettere dello stesso pezzo del bersaglio, ma su un altro sticker: lo
/// spigolo E (UL) e gli angoli K e P (DFR).
const _sameAsTarget = [
  SetupMovesEntry.edgeSetup('E'),
  SetupMovesEntry.cornerSetup('K'),
  SetupMovesEntry.cornerSetup('P'),
];
const _shortcut = SetupMovesEntry.edgeShortcut('A', 1);
const _edgeAlgorithm = SetupMovesEntry.edgeAlgorithm();
const _cornerAlgorithm = SetupMovesEntry.cornerAlgorithm();
const _parity = SetupMovesEntry.parityAlgorithm(2);

/// Gli stessi tipi, con il nome del tipo.
const _oneOfEach = [
  ('setup degli spigoli', _edgeSetup),
  ('setup degli angoli', _cornerSetup),
  ('scorciatoia', _shortcut),
  ('algoritmo degli spigoli', _edgeAlgorithm),
  ('algoritmo degli angoli', _cornerAlgorithm),
  ('parità', _parity),
];

void main() {
  late SetupMovesPreference preference;
  late SetupMovesEditor editor;
  late int persistCalls;
  late SetupMovesData? seenByPersist;
  Object? persistFailure;

  setUp(() {
    preference = SetupMovesPreference();
    persistCalls = 0;
    seenByPersist = null;
    persistFailure = null;
    editor = SetupMovesEditor(
      preference,
      persist: () async {
        persistCalls++;
        seenByPersist = preference.current;
        final failure = persistFailure;
        if (failure != null) {
          throw failure;
        }
      },
    );
  });

  group('SetupMovesEditor: allowsEmpty', () {
    test('il setup di D (spigoli) e di V (angoli) può essere vuoto', () {
      expect(SetupMovesEditor.allowsEmpty(_edgeTarget), isTrue);
      expect(SetupMovesEditor.allowsEmpty(_cornerTarget), isTrue);
    });

    test('il bersaglio è lo stesso dei dati di default', () {
      expect(edgeTargetLetter, 'D');
      expect(cornerTargetLetter, 'V');
      expect(defaultEdgeSetups[edgeTargetLetter], isEmpty);
      expect(defaultCornerSetups[cornerTargetLetter], isEmpty);
    });

    test('di default solo le due del bersaglio hanno il setup vuoto', () {
      expect(
        [
          for (final MapEntry(:key, :value) in defaultEdgeSetups.entries)
            if (value.isEmpty) key,
        ],
        [edgeTargetLetter],
      );
      expect(
        [
          for (final MapEntry(:key, :value) in defaultCornerSetups.entries)
            if (value.isEmpty) key,
        ],
        [cornerTargetLetter],
      );
    });

    test('nessun setup di un\'altra lettera può essere vuoto', () {
      for (final letter in LetterScheme.speffz.letters) {
        expect(
          SetupMovesEditor.allowsEmpty(SetupMovesEntry.edgeSetup(letter)),
          letter == edgeTargetLetter,
          reason: 'spigolo $letter',
        );
        expect(
          SetupMovesEditor.allowsEmpty(SetupMovesEntry.cornerSetup(letter)),
          letter == cornerTargetLetter,
          reason: 'angolo $letter',
        );
      }
    });

    test('le lettere sul pezzo del bersaglio hanno bisogno di mosse', () {
      for (final entry in _sameAsTarget) {
        expect(SetupMovesEditor.allowsEmpty(entry), isFalse, reason: '$entry');
      }
    });

    for (final (name, entry) in _oneOfEach.skip(2)) {
      test('$name non può essere vuoto', () {
        expect(SetupMovesEditor.allowsEmpty(entry), isFalse);
      });
    }
  });

  group('SetupMovesEditor: dati e predefiniti', () {
    test('i dati sono le mosse in uso', () {
      expect(editor.data, same(preference.current));
    });

    test('il predefinito di una voce sono le mosse di default', () {
      expect(
        editor.defaultOf(_edgeSetup),
        defaultSetupMovesData.edgeSetups['L'],
      );
      expect(
        editor.defaultOf(_edgeAlgorithm),
        defaultSetupMovesData.edgeAlgorithm,
      );
    });

    test('una voce senza default dà null', () {
      expect(editor.defaultOf(const SetupMovesEntry.edgeSetup('B')), isNull);
    });

    test("all'inizio nessuna voce è modificata", () {
      for (final entry in editor.data.entries) {
        expect(editor.isCustomized(entry), isFalse, reason: '$entry');
      }
    });

    test("una voce che non c'è non è modificata", () {
      expect(
        editor.isCustomized(const SetupMovesEntry.edgeSetup('B')),
        isFalse,
      );
    });
  });

  group('SetupMovesEditor: write', () {
    for (final (name, entry) in _oneOfEach) {
      test('scrive $name e lo mette in uso', () async {
        final result = await editor.write(entry, "R U R'");

        expect(result, SetupMovesSaveResult.saved);
        expect(editor.data.algorithmOf(entry).toString(), "R U R'");
        expect(editor.isCustomized(entry), isTrue);
      });
    }

    test('salva dopo aver messo in uso le mosse nuove', () async {
      await editor.write(_edgeSetup, 'R U');

      expect(persistCalls, 1);
      expect(seenByPersist!.algorithmOf(_edgeSetup).toString(), 'R U');
    });

    test('le altre voci restano come erano', () async {
      final before = editor.data;

      await editor.write(_edgeSetup, 'R U');

      for (final entry in before.entries) {
        if (entry == _edgeSetup) {
          continue;
        }
        expect(
          editor.data.algorithmOf(entry),
          before.algorithmOf(entry),
          reason: '$entry',
        );
      }
    });

    test('le mosse wide si scrivono come Rw', () async {
      await editor.write(_edgeAlgorithm, "Rw U2 M'");

      expect(editor.data.algorithmOf(_edgeAlgorithm).toString(), "Rw U2 M'");
    });

    test("scrivere ancora la stessa voce vale l'ultima", () async {
      await editor.write(_edgeSetup, 'R U');

      await editor.write(_edgeSetup, 'F2');

      expect(editor.data.algorithmOf(_edgeSetup).toString(), 'F2');
      expect(persistCalls, 2);
    });

    test('riscrivere le mosse di default toglie la modifica', () async {
      await editor.write(_edgeSetup, 'R U');
      final defaultText = editor.defaultOf(_edgeSetup).toString();

      await editor.write(_edgeSetup, defaultText);

      expect(editor.isCustomized(_edgeSetup), isFalse);
    });

    test('il setup del bersaglio può essere vuoto', () async {
      for (final entry in [_edgeTarget, _cornerTarget]) {
        final result = await editor.write(entry, '');

        expect(result, SetupMovesSaveResult.saved, reason: '$entry');
        expect(editor.data.algorithmOf(entry)!.isEmpty, isTrue);
      }
    });

    test('il setup di un\'altra lettera non si scrive vuoto', () async {
      final before = editor.data;

      for (final entry in [_edgeSetup, _cornerSetup, ..._sameAsTarget]) {
        final result = await editor.write(entry, ' ');

        expect(result, SetupMovesSaveResult.empty, reason: '$entry');
      }

      expect(editor.data, same(before));
      expect(persistCalls, 0);
    });

    test('un setup con una mossa si scrive per ogni lettera', () async {
      for (final entry in [_edgeSetup, _cornerSetup, ..._sameAsTarget]) {
        final result = await editor.write(entry, 'R');

        expect(result, SetupMovesSaveResult.saved, reason: '$entry');
        expect(editor.data.algorithmOf(entry).toString(), 'R');
      }
    });

    test('un algoritmo vuoto non si scrive', () async {
      final before = editor.data;

      final result = await editor.write(_edgeAlgorithm, '  ');

      expect(result, SetupMovesSaveResult.empty);
      expect(editor.data, same(before));
      expect(persistCalls, 0);
    });

    test('una notazione non valida non si scrive', () async {
      final before = editor.data;

      final result = await editor.write(_edgeSetup, 'R Q');

      expect(result, SetupMovesSaveResult.invalid);
      expect(editor.data, same(before));
      expect(persistCalls, 0);
    });

    test("una voce che non c'è non si scrive", () async {
      final before = editor.data;

      final result = await editor.write(
        const SetupMovesEntry.edgeSetup('B'),
        'R U',
      );

      expect(result, SetupMovesSaveResult.missing);
      expect(editor.data, same(before));
      expect(persistCalls, 0);
    });

    test('se il salvataggio fallisce le mosse restano in uso', () async {
      persistFailure = StateError('scrittura fallita');

      final result = await editor.write(_edgeSetup, 'R U');

      expect(result, SetupMovesSaveResult.notPersisted);
      expect(editor.data.algorithmOf(_edgeSetup).toString(), 'R U');
    });

    test('dopo un salvataggio fallito il successivo funziona', () async {
      persistFailure = StateError('scrittura fallita');
      await editor.write(_edgeSetup, 'R U');
      persistFailure = null;

      final result = await editor.write(_edgeSetup, 'F2');

      expect(result, SetupMovesSaveResult.saved);
      expect(persistCalls, 2);
    });
  });
}
