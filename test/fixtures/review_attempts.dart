import 'package:blindsolveit/entities/attempt.dart';
import 'package:blindsolveit/entities/attempt_preferences.dart';
import 'package:blindsolveit/entities/letter_scheme.dart';
import 'package:blindsolveit/entities/method.dart';
import 'package:blindsolveit/entities/orientation.dart';
import 'package:blindsolveit/entities/outcome.dart';
import 'package:blindsolveit/entities/saved_attempt.dart';
import 'package:blindsolveit/entities/solve_diagnosis.dart';
import 'package:blindsolveit/entities/timed_move.dart';

import 'move_text.dart';

// Tentativi di prova per le prove della revisione: uno scramble corto e poche
// mosse, con istanti scelti per mettere alla prova i ritmi della riproduzione.

/// Lo scramble dei tentativi di prova.
const reviewScramble = "R U' F2";

/// Le mosse dell'esecuzione di prova.
const reviewMoves = "U R U' F";

/// Gli istanti delle mosse di prova: 100 ms, 800 ms e 9,1 s tra una e
/// l'altra. Oltre le quattro mosse seguono a 100 ms l'una dall'altra.
List<int> reviewTimestamps(int count) => [
  for (var index = 0; index < count; index++)
    index < 4 ? const [2000, 2100, 2900, 12000][index] : 12000 + 100 * index,
];

/// Un tentativo con lo scramble [scramble] (quello di prova se non è dato), le
/// mosse [moves] e il cubo tenuto come dice [orientation]. La memo comincia a
/// 1300 e il tentativo finisce mezzo secondo dopo l'ultima mossa. Senza mosse
/// l'esecuzione non è mai cominciata.
Attempt reviewAttempt({
  String moves = reviewMoves,
  String scramble = reviewScramble,
  Orientation orientation = Orientation.standard,
}) {
  final list = readMoves(moves);
  final timestamps = reviewTimestamps(list.length);
  return Attempt(
    scramble: readMoves(scramble),
    preferences: AttemptPreferences(
      method: Method.oldPochmann,
      scheme: LetterScheme.speffz,
      orientation: orientation,
    ),
    moves: [
      for (var index = 0; index < list.length; index++)
        TimedMove(list[index], timestamps[index]),
    ],
    memoStartedAt: 1300,
    executionStartedAt: list.isEmpty ? null : timestamps.first,
    endedAt: list.isEmpty ? 5000 : timestamps.last + 500,
  );
}

/// Il tentativo salvato con id [id] e l'esito [outcome], senza controllare che
/// l'esito sia quello che le mosse darebbero.
SavedAttempt reviewSaved({
  int id = 1,
  Outcome outcome = Outcome.dnf,
  Attempt? attempt,
  DateTime? savedAt,
  String note = '',
  Set<ErrorCause> userCauses = const {},
}) => SavedAttempt(
  id: id,
  savedAt: savedAt ?? DateTime.utc(2026, 11, 12, 10, 30),
  attempt: attempt ?? reviewAttempt(),
  outcome: outcome,
  note: note,
  userCauses: userCauses,
);
