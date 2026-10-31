/// Evento decodificato da un messaggio del cubo GAN.
sealed class GanCubeEvent {
  const GanCubeEvent();
}

/// Una mossa di faccia, di un quarto di giro.
class GanMoveEvent extends GanCubeEvent {
  const GanMoveEvent({
    required this.serial,
    required this.face,
    required this.direction,
    required this.cubeTimestamp,
  });

  /// Numero progressivo della mossa (0-255, poi riparte da 0).
  final int serial;

  /// Faccia nell'ordine del protocollo: 0 U, 1 R, 2 F, 3 D, 4 L, 5 B.
  final int face;

  /// Verso: 0 orario, 1 antiorario.
  final int direction;

  /// Istante della mossa secondo l'orologio interno del cubo, in millisecondi.
  final int cubeTimestamp;

  /// La mossa in notazione comune, per esempio "R" o "U'".
  String get move => 'URFDLB'[face] + (direction == 1 ? "'" : '');
}

/// Stato del cubo: posizione e orientamento di angoli e spigoli.
class GanFaceletsEvent extends GanCubeEvent {
  const GanFaceletsEvent({
    required this.serial,
    required this.cp,
    required this.co,
    required this.ep,
    required this.eo,
    required this.facelets,
  });

  /// Numero progressivo dell'ultima mossa già contata nello stato.
  final int serial;

  /// Permutazione degli angoli: 8 valori da 0 a 7.
  final List<int> cp;

  /// Orientamento degli angoli: 8 valori da 0 a 2.
  final List<int> co;

  /// Permutazione degli spigoli: 12 valori da 0 a 11.
  final List<int> ep;

  /// Orientamento degli spigoli: 12 valori da 0 a 1.
  final List<int> eo;

  /// Lo stesso stato come stringa di 54 caratteri (notazione di Kociemba).
  final String facelets;
}

/// Livello di carica della batteria del cubo.
class GanBatteryEvent extends GanCubeEvent {
  const GanBatteryEvent({required this.level});

  /// Percentuale da 0 a 100.
  final int level;
}

/// Una mossa letta dalla cronologia del cubo.
class GanHistoryMove {
  const GanHistoryMove({
    required this.serial,
    required this.face,
    required this.direction,
  });

  /// Numero progressivo della mossa (0-255, poi riparte da 0).
  final int serial;

  /// Faccia nell'ordine del protocollo: 0 U, 1 R, 2 F, 3 D, 4 L, 5 B.
  final int face;

  /// Verso: 0 orario, 1 antiorario.
  final int direction;

  /// La mossa in notazione comune, per esempio "R" o "U'".
  String get move => 'URFDLB'[face] + (direction == 1 ? "'" : '');
}

/// Le ultime mosse del cubo, mandate in risposta alla richiesta della
/// cronologia.
class GanMoveHistoryEvent extends GanCubeEvent {
  const GanMoveHistoryEvent({required this.moves});

  /// Le mosse, dalla più recente alla più vecchia. Il cubo non manda quelle
  /// che non ha: ne possono mancare, ma non ce n'è mai una con un numero di
  /// serie sbagliato.
  final List<GanHistoryMove> moves;
}
