import 'package:blindsolveit/entities/letter_scheme.dart';
import 'package:blindsolveit/entities/orientation.dart';
import 'package:blindsolveit/entities/setup_algorithm.dart';
import 'package:blindsolveit/entities/setup_moves_data.dart';
import 'package:blindsolveit/entities/sticker.dart';
import 'package:blindsolveit/use_cases/old_pochmann_defaults.dart';

/// Le setup moves e gli algoritmi del metodo, nella forma scritta.
///
/// Per ogni lettera dà il setup che porta lo sticker nel bersaglio (D per gli
/// spigoli, V per gli angoli), per ogni tipo di pezzo l'algoritmo che scambia
/// il buffer con il bersaglio e gli algoritmi di parità. Li legge da un
/// [SetupMovesData]: quelli salvati dall'utente nelle preferenze (copiati in
/// ogni tentativo) o, senza dati, quelli di default di Old Pochmann con lo
/// schema Speffz (`defaultSetupMovesData`).
///
/// Le tabelle sono legate allo sticker (il posto in cui lo vede l'utente),
/// non alla lettera: se l'utente cambia lo schema di lettere, il setup resta
/// quello dello stesso sticker. La forma scritta si riferisce a ciò che
/// l'utente vede, quindi non dipende da come tiene il cubo: per passare da
/// lettera a sticker si usa l'orientazione standard, in cui i nomi delle
/// facce dell'utente e del cubo coincidono.
class SetupMovesManager {
  /// Crea il gestore con i [data] dati, o con quelli di default senza. Senza
  /// [scheme] le lettere sono quelle di Speffz.
  factory SetupMovesManager({LetterScheme? scheme, SetupMovesData? data}) {
    return SetupMovesManager._(
      scheme ?? LetterScheme.speffz,
      data ?? defaultSetupMovesData,
    );
  }

  SetupMovesManager._(this._scheme, this.data)
    : _edgeSetups = {
        for (final MapEntry(:key, :value) in data.edgeSetups.entries)
          _defaultEdge(key): value,
      },
      _cornerSetups = {
        for (final MapEntry(:key, :value) in data.cornerSetups.entries)
          _defaultCorner(key): value,
      },
      _edgeShortcuts = {
        for (final MapEntry(:key, :value) in data.edgeShortcuts.entries)
          _defaultEdge(key): value,
      },
      edgeAlgorithm = data.edgeAlgorithm,
      cornerAlgorithm = data.cornerAlgorithm,
      parityAlgorithms = data.parityAlgorithms;

  /// I dati con cui il gestore è stato costruito.
  final SetupMovesData data;

  /// Lo schema con cui si cercano le lettere.
  final LetterScheme _scheme;

  /// I setup degli spigoli, per sticker.
  final Map<EdgeSticker, SetupAlgorithm> _edgeSetups;

  /// I setup degli angoli, per sticker.
  final Map<CornerSticker, SetupAlgorithm> _cornerSetups;

  /// Gli algoritmi che scambiano direttamente con uno spigolo, per sticker.
  final Map<EdgeSticker, List<SetupAlgorithm>> _edgeShortcuts;

  /// L'algoritmo che scambia il buffer degli spigoli con il bersaglio: di
  /// default la T-perm.
  final SetupAlgorithm edgeAlgorithm;

  /// L'algoritmo che scambia il buffer degli angoli con il bersaglio: di
  /// default la Y-perm senza la prima e l'ultima mossa.
  final SetupAlgorithm cornerAlgorithm;

  /// Gli algoritmi di parità, il primo è quello predefinito. Si eseguono
  /// quando le lettere sono in numero dispari.
  final List<SetupAlgorithm> parityAlgorithms;

  /// L'algoritmo di parità predefinito: di default la Ra-perm.
  SetupAlgorithm get parityAlgorithm => parityAlgorithms.first;

  /// Il setup della [letter] degli spigoli: le mosse che portano lo sticker
  /// nel bersaglio. È vuoto per la lettera che sta già nel bersaglio (D in
  /// Speffz) e null per gli sticker del buffer, che non si scambiano con il
  /// buffer (B e M in Speffz).
  ///
  /// Lancia [ArgumentError] se la lettera non è nello schema.
  SetupAlgorithm? edgeSetup(String letter) {
    final sticker = _scheme.edgeWithLetter(letter, Orientation.standard);
    return _edgeSetups[sticker];
  }

  /// Il setup della [letter] degli angoli: le mosse che portano lo sticker
  /// nel bersaglio. È vuoto per la lettera che sta già nel bersaglio (V in
  /// Speffz) e null per gli sticker del buffer (A, E e R in Speffz).
  ///
  /// Lancia [ArgumentError] se la lettera non è nello schema.
  SetupAlgorithm? cornerSetup(String letter) {
    final sticker = _scheme.cornerWithLetter(letter, Orientation.standard);
    return _cornerSetups[sticker];
  }

  /// Gli algoritmi che scambiano il buffer degli spigoli direttamente con la
  /// [letter], senza setup (in Speffz la Ja-perm per A e la Jb-perm per C),
  /// il primo è quello predefinito. La lista è vuota se per quella lettera
  /// non ce ne sono.
  ///
  /// Lancia [ArgumentError] se la lettera non è nello schema.
  List<SetupAlgorithm> edgeShortcuts(String letter) {
    final sticker = _scheme.edgeWithLetter(letter, Orientation.standard);
    return _edgeShortcuts[sticker] ?? const [];
  }

  /// Lo sticker di spigolo che ha la [letter] di Speffz, per le tabelle di
  /// default.
  static EdgeSticker _defaultEdge(String letter) {
    return LetterScheme.speffz.edgeWithLetter(letter, Orientation.standard);
  }

  /// Lo sticker di angolo che ha la [letter] di Speffz, per le tabelle di
  /// default.
  static CornerSticker _defaultCorner(String letter) {
    return LetterScheme.speffz.cornerWithLetter(letter, Orientation.standard);
  }
}
