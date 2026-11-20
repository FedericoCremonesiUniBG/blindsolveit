import 'package:blindsolveit/entities/setup_algorithm.dart';
import 'package:blindsolveit/entities/setup_moves_entry.dart';

/// Le setup moves e gli algoritmi che l'utente usa, nella forma scritta: la
/// categoria di dati che l'utente tiene nelle sue preferenze e che ogni
/// tentativo copia.
///
/// Le setup e le scorciatoie sono legate alla lettera di Speffz, che dà lo
/// sticker: se l'utente cambia schema di lettere, lo sticker resta lo stesso
/// (vedi `SetupMovesManager`). Gli algoritmi di scambio sono uno per tipo di
/// pezzo, quelli di parità almeno uno, il primo è il predefinito.
///
/// I dati non cambiano: [replaced] dà dati nuovi con una voce diversa. Le
/// voci si scrivono con [entries] e si leggono con [algorithmOf], senza
/// conoscere le tabelle. I valori di default di Old Pochmann sono in
/// `defaultSetupMovesData`.
final class SetupMovesData {
  /// Crea i dati. Le tabelle si copiano, con le lettere in ordine, e non si
  /// possono modificare. Lancia [ArgumentError] se [parityAlgorithms] è
  /// vuota.
  SetupMovesData({
    required Map<String, SetupAlgorithm> edgeSetups,
    required Map<String, SetupAlgorithm> cornerSetups,
    required Map<String, List<SetupAlgorithm>> edgeShortcuts,
    required this.edgeAlgorithm,
    required this.cornerAlgorithm,
    required Iterable<SetupAlgorithm> parityAlgorithms,
  }) : edgeSetups = _sorted(edgeSetups, (value) => value),
       cornerSetups = _sorted(cornerSetups, (value) => value),
       edgeShortcuts = _sorted(
         edgeShortcuts,
         (value) => List<SetupAlgorithm>.unmodifiable(value),
       ),
       parityAlgorithms = List<SetupAlgorithm>.unmodifiable(parityAlgorithms) {
    if (this.parityAlgorithms.isEmpty) {
      throw ArgumentError('Serve almeno un algoritmo di parità');
    }
  }

  /// I setup degli spigoli, per lettera di Speffz.
  final Map<String, SetupAlgorithm> edgeSetups;

  /// I setup degli angoli, per lettera di Speffz.
  final Map<String, SetupAlgorithm> cornerSetups;

  /// Gli algoritmi che scambiano il buffer degli spigoli direttamente con una
  /// lettera, per lettera di Speffz; il primo di ogni lettera è il
  /// predefinito.
  final Map<String, List<SetupAlgorithm>> edgeShortcuts;

  /// L'algoritmo che scambia il buffer degli spigoli con il bersaglio.
  final SetupAlgorithm edgeAlgorithm;

  /// L'algoritmo che scambia il buffer degli angoli con il bersaglio.
  final SetupAlgorithm cornerAlgorithm;

  /// Gli algoritmi di parità, il primo è quello predefinito.
  final List<SetupAlgorithm> parityAlgorithms;

  /// Tutte le voci, in un ordine fisso: i setup degli spigoli, quelli degli
  /// angoli, le scorciatoie, l'algoritmo degli spigoli, quello degli angoli e
  /// la parità. Dentro ogni gruppo le lettere sono in ordine alfabetico e le
  /// varianti in ordine di posto.
  List<SetupMovesEntry> get entries => [
    for (final letter in edgeSetups.keys) SetupMovesEntry.edgeSetup(letter),
    for (final letter in cornerSetups.keys) SetupMovesEntry.cornerSetup(letter),
    for (final MapEntry(:key, :value) in edgeShortcuts.entries)
      for (var variant = 0; variant < value.length; variant++)
        SetupMovesEntry.edgeShortcut(key, variant),
    const SetupMovesEntry.edgeAlgorithm(),
    const SetupMovesEntry.cornerAlgorithm(),
    for (var variant = 0; variant < parityAlgorithms.length; variant++)
      SetupMovesEntry.parityAlgorithm(variant),
  ];

  /// Le mosse della [entry], o null se i dati non hanno quella voce (una
  /// lettera senza setup, una variante che non c'è).
  SetupAlgorithm? algorithmOf(SetupMovesEntry entry) {
    return switch (entry.kind) {
      SetupMovesKind.edgeSetup => edgeSetups[entry.letter],
      SetupMovesKind.cornerSetup => cornerSetups[entry.letter],
      SetupMovesKind.edgeShortcut => _variant(
        edgeShortcuts[entry.letter],
        entry.variant,
      ),
      SetupMovesKind.edgeAlgorithm => edgeAlgorithm,
      SetupMovesKind.cornerAlgorithm => cornerAlgorithm,
      SetupMovesKind.parityAlgorithm => _variant(
        parityAlgorithms,
        entry.variant,
      ),
    };
  }

  /// I dati con le mosse della [entry] sostituite da [algorithm]; questi dati
  /// non cambiano.
  ///
  /// Lancia [ArgumentError] se i dati non hanno la [entry]: le voci non si
  /// aggiungono né si tolgono, si riscrivono.
  SetupMovesData replaced(SetupMovesEntry entry, SetupAlgorithm algorithm) {
    if (algorithmOf(entry) == null) {
      throw ArgumentError.value(entry, 'entry', 'Voce non presente');
    }
    final kind = entry.kind;
    final letter = entry.letter;
    return SetupMovesData(
      edgeSetups: kind == SetupMovesKind.edgeSetup
          ? {...edgeSetups, letter!: algorithm}
          : edgeSetups,
      cornerSetups: kind == SetupMovesKind.cornerSetup
          ? {...cornerSetups, letter!: algorithm}
          : cornerSetups,
      edgeShortcuts: kind == SetupMovesKind.edgeShortcut
          ? {
              ...edgeShortcuts,
              letter!: _withVariant(
                edgeShortcuts[letter]!,
                entry.variant,
                algorithm,
              ),
            }
          : edgeShortcuts,
      edgeAlgorithm: kind == SetupMovesKind.edgeAlgorithm
          ? algorithm
          : edgeAlgorithm,
      cornerAlgorithm: kind == SetupMovesKind.cornerAlgorithm
          ? algorithm
          : cornerAlgorithm,
      parityAlgorithms: kind == SetupMovesKind.parityAlgorithm
          ? _withVariant(parityAlgorithms, entry.variant, algorithm)
          : parityAlgorithms,
    );
  }

  @override
  bool operator ==(Object other) {
    if (other is! SetupMovesData) {
      return false;
    }
    final mine = entries;
    final theirs = other.entries;
    if (mine.length != theirs.length) {
      return false;
    }
    for (var index = 0; index < mine.length; index++) {
      if (mine[index] != theirs[index] ||
          algorithmOf(mine[index]) != other.algorithmOf(theirs[index])) {
        return false;
      }
    }
    return true;
  }

  @override
  int get hashCode => Object.hashAll([
    for (final entry in entries) Object.hash(entry, algorithmOf(entry)),
  ]);

  @override
  String toString() => 'SetupMovesData(${entries.length} voci)';

  /// La copia di [source] con le lettere in ordine alfabetico, non
  /// modificabile, con i valori passati per [copy].
  static Map<String, T> _sorted<S, T>(
    Map<String, S> source,
    T Function(S value) copy,
  ) {
    final letters = source.keys.toList()..sort();
    return Map<String, T>.unmodifiable({
      for (final letter in letters) letter: copy(source[letter] as S),
    });
  }

  /// La variante [index] di [list], o null se [list] è null o è più corta.
  static SetupAlgorithm? _variant(List<SetupAlgorithm>? list, int index) {
    return list != null && index < list.length ? list[index] : null;
  }

  /// La copia di [list] con il posto [index] sostituito da [algorithm].
  static List<SetupAlgorithm> _withVariant(
    List<SetupAlgorithm> list,
    int index,
    SetupAlgorithm algorithm,
  ) {
    return [
      for (var i = 0; i < list.length; i++) i == index ? algorithm : list[i],
    ];
  }
}
