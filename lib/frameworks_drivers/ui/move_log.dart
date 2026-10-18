import 'package:blindsolveit/frameworks_drivers/gan_driver/gan_cube_events.dart';

/// Una riga del registro delle mosse (prototipo della card #13).
class MoveLogEntry {
  const MoveLogEntry({
    required this.gesture,
    required this.message,
    required this.move,
    required this.serial,
    required this.cubeTimestamp,
    required this.delta,
  });

  /// Numero del gesto a cui appartiene la mossa, da 1.
  final int gesture;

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
/// la precedente. Le mosse separate da una pausa più lunga di [gestureGap]
/// millisecondi appartengono a gesti diversi.
class MoveLog {
  MoveLog({this.gestureGap = 2000});

  final int gestureGap;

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
      var gesture = 1;
      int? delta;
      if (previous != null) {
        delta = move.cubeTimestamp - previous.cubeTimestamp;
        gesture = delta > gestureGap ? previous.gesture + 1 : previous.gesture;
      }
      _entries.add(
        MoveLogEntry(
          gesture: gesture,
          message: _messages,
          move: move.move,
          serial: move.serial,
          cubeTimestamp: move.cubeTimestamp,
          delta: delta,
        ),
      );
    }
  }

  void clear() {
    _entries.clear();
    _messages = 0;
  }
}
