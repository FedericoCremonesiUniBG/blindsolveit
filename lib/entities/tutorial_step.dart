import 'package:blindsolveit/entities/block_kind.dart';
import 'package:blindsolveit/entities/block_split.dart' show BlockPart;
import 'package:blindsolveit/entities/cube_state.dart';
import 'package:blindsolveit/entities/move.dart';
import 'package:blindsolveit/entities/sticker.dart';

/// Gli argomenti dei passi del tutorial di Old Pochmann, nell'ordine in cui
/// si spiegano (regole del metodo, sezione 8).
enum TutorialTopic {
  /// Le lettere di Speffz e i due buffer, quello degli spigoli e quello degli
  /// angoli.
  letters,

  /// Quale sticker sta nel buffer e in quale posto deve andare: è la prima
  /// lettera della memo.
  buffer,

  /// Il setup, che porta nel bersaglio lo sticker che sta nel posto della
  /// lettera.
  setup,

  /// Lo scambio tra buffer e bersaglio fatto dall'algoritmo.
  swap,

  /// L'annullamento del setup, che rimette a posto il resto del cubo.
  undo,

  /// La ripetizione per le altre lettere: tutte le memo prima, poi tutte le
  /// esecuzioni.
  repeat,

  /// Gli angoli, con la Y-perm senza la prima e l'ultima mossa.
  corners,

  /// Gli effetti che l'algoritmo ha sempre sull'altro tipo di pezzo.
  sideEffects,

  /// La parità, con la Ra-perm tra l'esecuzione degli spigoli e quella degli
  /// angoli.
  parity,

  /// Le lettere che restano dopo la parità: l'ultimo angolo, che finisce la
  /// soluzione.
  finish,
}

/// Una parte delle mosse di un passo del tutorial: il setup, l'algoritmo o
/// l'annullamento del setup di una lettera, oppure l'algoritmo di parità.
///
/// Le mosse sono quelle del cubo. Nel tutorial sono sempre mosse di faccia,
/// senza wide né rotazioni, quindi coincidono con quelle scritte.
final class TutorialPart {
  /// Una parte di tipo [kind] e di ruolo [part], con le [moves] date.
  ///
  /// [letter] è la lettera a cui appartiene, o `null` per la parità, che non
  /// ne ha.
  ///
  /// [highlightedEdges] e [highlightedCorners] sono i posti di spigolo e di
  /// angolo che si evidenziano all'inizio della parte, al posto degli sticker
  /// che si seguivano fino a lì. Se sono vuoti la parte non cambia gli sticker
  /// in evidenza, e si continuano a seguire quelli della parte prima.
  TutorialPart({
    required this.kind,
    required this.part,
    required List<Move> moves,
    this.letter,
    List<EdgeSticker> highlightedEdges = const [],
    List<CornerSticker> highlightedCorners = const [],
  }) : moves = List<Move>.unmodifiable(moves),
       highlightedEdges = List<EdgeSticker>.unmodifiable(highlightedEdges),
       highlightedCorners = List<CornerSticker>.unmodifiable(
         highlightedCorners,
       );

  /// Se la parte appartiene a una lettera degli spigoli, a una degli angoli o
  /// alla parità.
  final BlockKind kind;

  /// Se è il setup, l'algoritmo o l'annullamento del setup. La parità è un
  /// algoritmo.
  final BlockPart part;

  /// Le mosse della parte, nell'ordine in cui si eseguono.
  final List<Move> moves;

  /// La lettera di Speffz della parte, o `null` per la parità.
  final String? letter;

  /// I posti di spigolo da evidenziare all'inizio della parte, o nessuno se
  /// la parte continua a seguire gli sticker già in evidenza.
  final List<EdgeSticker> highlightedEdges;

  /// I posti di angolo da evidenziare all'inizio della parte, o nessuno se la
  /// parte continua a seguire gli sticker già in evidenza.
  final List<CornerSticker> highlightedCorners;

  /// Vero se la parte sceglie gli sticker da evidenziare, invece di continuare
  /// a seguire quelli di prima.
  bool get hasHighlight =>
      highlightedEdges.isNotEmpty || highlightedCorners.isNotEmpty;
}

/// Un passo del tutorial di Old Pochmann: uno stato del cubo da cui partire,
/// le mosse da animare e gli sticker da mettere in evidenza.
///
/// Il passo non contiene testi: dice di che cosa si parla ([topic]) e con
/// quali dati (lettere, mosse, posti), e la schermata sceglie le parole. Gli
/// stati si ricavano con il metodo vero (vedi `ContentService`), non sono
/// scritti a mano.
final class TutorialStep {
  /// Un passo su [topic] che parte da [start] ed esegue le mosse di [parts].
  ///
  /// [highlightedEdges] e [highlightedCorners] sono i posti di spigolo e di
  /// angolo da evidenziare all'inizio del passo: gli sticker che ci stanno si
  /// seguono mentre le mosse li spostano, finché una parte non ne sceglie
  /// altri ([TutorialPart.highlightedEdges]). [edgeMemo] e [cornerMemo] sono
  /// le lettere dell'esempio a cui il passo appartiene, nell'ordine in cui si
  /// eseguono. [scramble] è il numero di quell'esempio (1, 2...), o `null` nei
  /// passi che mostrano il cubo risolto.
  TutorialStep({
    required this.topic,
    required this.start,
    this.scramble,
    List<TutorialPart> parts = const [],
    List<EdgeSticker> highlightedEdges = const [],
    List<CornerSticker> highlightedCorners = const [],
    List<String> edgeMemo = const [],
    List<String> cornerMemo = const [],
  }) : parts = List<TutorialPart>.unmodifiable(parts),
       moves = List<Move>.unmodifiable([
         for (final part in parts) ...part.moves,
       ]),
       highlightedEdges = List<EdgeSticker>.unmodifiable(highlightedEdges),
       highlightedCorners = List<CornerSticker>.unmodifiable(
         highlightedCorners,
       ),
       edgeMemo = List<String>.unmodifiable(edgeMemo),
       cornerMemo = List<String>.unmodifiable(cornerMemo);

  /// Di che cosa parla il passo.
  final TutorialTopic topic;

  /// Lo stato del cubo all'inizio del passo.
  final CubeState start;

  /// Il numero dell'esempio (lo scramble) che il passo risolve, a partire da
  /// 1, o `null` se il passo mostra il cubo risolto e non ne risolve nessuno.
  /// I passi dello stesso esempio si concatenano.
  final int? scramble;

  /// Le parti delle mosse del passo, nell'ordine in cui si eseguono. Vuote
  /// nei passi che si limitano a mostrare il cubo.
  final List<TutorialPart> parts;

  /// Tutte le mosse del passo di seguito, per l'animazione.
  final List<Move> moves;

  /// I posti di spigolo da evidenziare all'inizio del passo.
  final List<EdgeSticker> highlightedEdges;

  /// I posti di angolo da evidenziare all'inizio del passo.
  final List<CornerSticker> highlightedCorners;

  /// Le lettere degli spigoli dell'esempio del passo.
  final List<String> edgeMemo;

  /// Le lettere degli angoli dell'esempio del passo.
  final List<String> cornerMemo;

  /// Lo stato del cubo alla fine del passo, dopo le sue mosse.
  CubeState get end => start.applyAll(moves);
}
