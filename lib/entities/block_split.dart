/// Le tre parti di un blocco di Old Pochmann: il setup che porta lo sticker
/// al posto giusto, l'algoritmo che lo scambia con il buffer e l'annullamento
/// del setup che rimette a posto il resto del cubo.
enum BlockPart { setup, algorithm, undo }

/// Come le mosse di un blocco riconosciuto si dividono nelle sue tre parti.
///
/// Le parti sono consecutive e nell'ordine setup, algoritmo, annullamento del
/// setup. Una parte può essere vuota: una scorciatoia o una parità non hanno
/// setup, e quando due blocchi vicini si annullano a vicenda le mosse sul
/// confine (l'ultima del primo e la prima del secondo) spariscono dalla parte
/// che le avrebbe avute.
final class BlockSplit {
  /// Una divisione con [setup], [algorithm] e [undo] mosse. Il numero di mosse
  /// di una parte non è mai negativo.
  const BlockSplit({
    required this.setup,
    required this.algorithm,
    required this.undo,
  }) : assert(setup >= 0, 'Il setup ha un numero negativo di mosse'),
       assert(algorithm >= 0, "L'algoritmo ha un numero negativo di mosse"),
       assert(undo >= 0, "L'annullamento ha un numero negativo di mosse");

  /// Le mosse del setup.
  final int setup;

  /// Le mosse dell'algoritmo.
  final int algorithm;

  /// Le mosse dell'annullamento del setup.
  final int undo;

  /// Tutte le mosse del blocco.
  int get total => setup + algorithm + undo;

  /// Le mosse della [part].
  int countOf(BlockPart part) => switch (part) {
    BlockPart.setup => setup,
    BlockPart.algorithm => algorithm,
    BlockPart.undo => undo,
  };

  @override
  bool operator ==(Object other) =>
      other is BlockSplit &&
      other.setup == setup &&
      other.algorithm == algorithm &&
      other.undo == undo;

  @override
  int get hashCode => Object.hash(setup, algorithm, undo);

  @override
  String toString() => 'BlockSplit($setup + $algorithm + $undo)';
}
