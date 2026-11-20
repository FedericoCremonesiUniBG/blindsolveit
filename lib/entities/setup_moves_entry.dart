/// Il tipo di una voce della tabella delle setup moves e degli algoritmi.
enum SetupMovesKind {
  /// Il setup di una lettera degli spigoli.
  edgeSetup,

  /// Il setup di una lettera degli angoli.
  cornerSetup,

  /// Un algoritmo che scambia il buffer degli spigoli direttamente con una
  /// lettera, senza setup (la Ja-perm e la Jb-perm).
  edgeShortcut,

  /// L'algoritmo che scambia il buffer degli spigoli con il bersaglio.
  edgeAlgorithm,

  /// L'algoritmo che scambia il buffer degli angoli con il bersaglio.
  cornerAlgorithm,

  /// Un algoritmo di parità.
  parityAlgorithm;

  /// Vero se le voci di questo tipo sono legate a una lettera: i setup e le
  /// scorciatoie.
  bool get hasLetter =>
      this == edgeSetup || this == cornerSetup || this == edgeShortcut;
}

/// Una voce della tabella delle setup moves e degli algoritmi: ciò che
/// l'utente vede come una riga dell'elenco e che può scrivere o esercitare.
///
/// La voce dice solo qual è, non quali mosse ha: le mosse stanno in
/// `SetupMovesData`, che le cerca con la voce. La [letter] è quella di
/// Speffz, lo schema con cui sono salvate le tabelle; la [variant] conta da 0
/// (la prima è quella predefinita) e distingue le scorciatoie della stessa
/// lettera e gli algoritmi di parità.
final class SetupMovesEntry {
  const SetupMovesEntry._(this.kind, this.letter, this.variant);

  /// Il setup della [letter] degli spigoli.
  const SetupMovesEntry.edgeSetup(String letter)
    : this._(SetupMovesKind.edgeSetup, letter, 0);

  /// Il setup della [letter] degli angoli.
  const SetupMovesEntry.cornerSetup(String letter)
    : this._(SetupMovesKind.cornerSetup, letter, 0);

  /// La scorciatoia numero [variant] della [letter] degli spigoli.
  const SetupMovesEntry.edgeShortcut(String letter, int variant)
    : this._(SetupMovesKind.edgeShortcut, letter, variant);

  /// L'algoritmo di scambio degli spigoli.
  const SetupMovesEntry.edgeAlgorithm()
    : this._(SetupMovesKind.edgeAlgorithm, null, 0);

  /// L'algoritmo di scambio degli angoli.
  const SetupMovesEntry.cornerAlgorithm()
    : this._(SetupMovesKind.cornerAlgorithm, null, 0);

  /// L'algoritmo di parità numero [variant].
  const SetupMovesEntry.parityAlgorithm(int variant)
    : this._(SetupMovesKind.parityAlgorithm, null, variant);

  /// Il tipo della voce.
  final SetupMovesKind kind;

  /// La lettera di Speffz, per i setup e le scorciatoie; null per gli altri
  /// tipi.
  final String? letter;

  /// Il posto tra le voci dello stesso tipo e della stessa lettera, da 0.
  final int variant;

  @override
  bool operator ==(Object other) =>
      other is SetupMovesEntry &&
      other.kind == kind &&
      other.letter == letter &&
      other.variant == variant;

  @override
  int get hashCode => Object.hash(kind, letter, variant);

  @override
  String toString() => 'SetupMovesEntry(${kind.name}, $letter, $variant)';
}
