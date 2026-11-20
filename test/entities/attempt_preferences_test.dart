import 'package:flutter_test/flutter_test.dart';

import 'package:blindsolveit/entities/attempt_preferences.dart';
import 'package:blindsolveit/entities/letter_scheme.dart';
import 'package:blindsolveit/entities/method.dart';
import 'package:blindsolveit/entities/move.dart';
import 'package:blindsolveit/entities/orientation.dart';
import 'package:blindsolveit/entities/setup_algorithm.dart';
import 'package:blindsolveit/entities/setup_moves_data.dart';
import 'package:blindsolveit/entities/setup_moves_entry.dart';

/// Preferenze con i valori di default. Create a tempo di esecuzione, così il
/// confronto tra due preferenze non dipende da costanti condivise.
AttemptPreferences _defaults() => AttemptPreferences(
  method: Method.oldPochmann,
  scheme: LetterScheme.speffz,
  orientation: Orientation.standard,
);

/// Dati minimi delle setup moves, con un solo setup di spigoli: [letterSetup]
/// per la lettera A.
SetupMovesData _setupMoves([String letterSetup = "Lw2 D' L2"]) =>
    SetupMovesData(
      edgeSetups: {'A': SetupAlgorithm.parse(letterSetup)},
      cornerSetups: const {},
      edgeShortcuts: const {},
      edgeAlgorithm: SetupAlgorithm.parse("R U R' U'"),
      cornerAlgorithm: SetupAlgorithm.parse("F R F' R'"),
      parityAlgorithms: [SetupAlgorithm.parse('R U2')],
    );

/// Giallo in alto e verde davanti: la rotazione `z2` rispetto allo standard.
Orientation _yellowTop() =>
    Orientation.fromTopAndFront(top: Face.down, front: Face.front);

void main() {
  group('AttemptPreferences', () {
    test('conserva metodo, schema e orientazione', () {
      final yellowTop = _yellowTop();
      final preferences = AttemptPreferences(
        method: Method.oldPochmann,
        scheme: LetterScheme.speffz,
        orientation: yellowTop,
      );

      expect(preferences.method, same(Method.oldPochmann));
      expect(preferences.scheme, same(LetterScheme.speffz));
      expect(preferences.orientation, yellowTop);
    });

    test('due preferenze con gli stessi valori sono uguali', () {
      expect(_defaults(), _defaults());
      expect(_defaults().hashCode, _defaults().hashCode);
    });

    test("cambiando l'orientazione le preferenze sono diverse", () {
      final other = AttemptPreferences(
        method: Method.oldPochmann,
        scheme: LetterScheme.speffz,
        orientation: _yellowTop(),
      );

      expect(_defaults(), isNot(other));
    });

    test('cambiando il metodo le preferenze sono diverse', () {
      final otherMethod = Method(
        name: 'Altro',
        edgeBuffer: Method.oldPochmann.edgeBuffer,
        edgeTarget: Method.oldPochmann.edgeTarget,
        cornerBuffer: Method.oldPochmann.cornerBuffer,
        cornerTarget: Method.oldPochmann.cornerTarget,
      );
      final other = AttemptPreferences(
        method: otherMethod,
        scheme: LetterScheme.speffz,
        orientation: Orientation.standard,
      );

      expect(_defaults(), isNot(other));
    });

    test('senza setup moves dichiarate il valore è null', () {
      expect(_defaults().setupMoves, isNull);
    });

    test('conserva le setup moves e gli algoritmi', () {
      final data = _setupMoves();
      final preferences = AttemptPreferences(
        method: Method.oldPochmann,
        scheme: LetterScheme.speffz,
        orientation: Orientation.standard,
        setupMoves: data,
      );

      expect(preferences.setupMoves, data);
      expect(
        preferences.setupMoves!.algorithmOf(
          const SetupMovesEntry.edgeSetup('A'),
        ),
        SetupAlgorithm.parse("Lw2 D' L2"),
      );
    });

    test('due preferenze con le stesse setup moves sono uguali', () {
      AttemptPreferences withSetupMoves(SetupMovesData data) =>
          AttemptPreferences(
            method: Method.oldPochmann,
            scheme: LetterScheme.speffz,
            orientation: Orientation.standard,
            setupMoves: data,
          );

      expect(withSetupMoves(_setupMoves()), withSetupMoves(_setupMoves()));
      expect(
        withSetupMoves(_setupMoves()).hashCode,
        withSetupMoves(_setupMoves()).hashCode,
      );
    });

    test('cambiando le setup moves le preferenze sono diverse', () {
      AttemptPreferences withSetupMoves(SetupMovesData? data) =>
          AttemptPreferences(
            method: Method.oldPochmann,
            scheme: LetterScheme.speffz,
            orientation: Orientation.standard,
            setupMoves: data,
          );

      expect(withSetupMoves(_setupMoves()), isNot(withSetupMoves(null)));
      expect(
        withSetupMoves(_setupMoves()),
        isNot(withSetupMoves(_setupMoves('R'))),
      );
    });

    test('toString nomina il metodo e lo schema', () {
      final text = _defaults().toString();

      expect(text, contains('Old Pochmann'));
      expect(text, contains('Speffz'));
    });
  });
}
