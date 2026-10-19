import 'package:blindsolveit/frameworks_drivers/gan_driver/gan_cube_events.dart';

/// Una riga del registro delle mosse (prototipo delle card #13, #14 e #15).
class MoveLogEntry {
  const MoveLogEntry({
    required this.message,
    required this.move,
    required this.serial,
    required this.cubeTimestamp,
    required this.delta,
  });

  /// Numero della notifica che portava la mossa, da 1. Si contano solo le
  /// notifiche che contengono almeno una mossa.
  final int message;

  final String move;
  final int serial;
  final int cubeTimestamp;

  /// Millisecondi dalla mossa precedente secondo l'orologio del cubo, oppure
  /// `null` per la prima mossa del registro.
  final int? delta;
}

/// Una riga del registro che non è una mossa (stato, batteria, comando
/// inviato).
class MoveLogNote {
  const MoveLogNote({
    required this.moves,
    required this.text,
    required this.count,
  });

  /// Numero di mosse già nel registro quando la riga è arrivata: dice dove
  /// va messa tra le mosse.
  final int moves;

  final String text;

  /// Quante volte di fila è arrivata la stessa riga, senza altro in mezzo.
  final int count;
}

/// Registro delle mosse ricevute dal cubo, con l'intervallo tra una mossa e
/// la precedente, e delle altre righe (stato, batteria, comandi) con il loro
/// posto tra le mosse.
class MoveLog {
  final List<MoveLogEntry> _entries = [];
  final List<MoveLogNote> _notes = [];
  int _messages = 0;

  List<MoveLogEntry> get entries => List.unmodifiable(_entries);

  List<MoveLogNote> get notes => List.unmodifiable(_notes);

  /// Aggiunge le mosse arrivate nella stessa notifica, nell'ordine in cui il
  /// cubo le ha scritte.
  void addMessage(List<GanMoveEvent> moves) {
    if (moves.isEmpty) return;
    _messages++;
    for (final move in moves) {
      final previous = _entries.lastOrNull;
      _entries.add(
        MoveLogEntry(
          message: _messages,
          move: move.move,
          serial: move.serial,
          cubeTimestamp: move.cubeTimestamp,
          delta: previous == null
              ? null
              : move.cubeTimestamp - previous.cubeTimestamp,
        ),
      );
    }
  }

  /// Aggiunge una riga che non è una mossa. Se è uguale all'ultima riga e
  /// nel frattempo non è arrivato altro, aumenta solo il contatore di quella.
  void addNote(String text) {
    final moves = _entries.length;
    final last = _notes.lastOrNull;
    if (last != null && last.moves == moves && last.text == text) {
      _notes[_notes.length - 1] = MoveLogNote(
        moves: moves,
        text: text,
        count: last.count + 1,
      );
    } else {
      _notes.add(MoveLogNote(moves: moves, text: text, count: 1));
    }
  }

  void clear() {
    _entries.clear();
    _notes.clear();
    _messages = 0;
  }
}
