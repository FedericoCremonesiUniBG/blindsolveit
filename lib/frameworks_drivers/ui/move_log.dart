import 'package:blindsolveit/frameworks_drivers/gan_driver/gan_cube_events.dart';

/// Una riga del registro delle mosse (prototipo delle card #13 e #14).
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

/// Registro delle mosse ricevute dal cubo, con l'intervallo tra una mossa e
/// la precedente.
class MoveLog {
  final List<MoveLogEntry> _entries = [];
  int _messages = 0;

  List<MoveLogEntry> get entries => List.unmodifiable(_entries);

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

  void clear() {
    _entries.clear();
    _messages = 0;
  }
}
