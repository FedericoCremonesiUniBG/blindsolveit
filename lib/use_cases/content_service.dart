import 'package:blindsolveit/entities/block_kind.dart';
import 'package:blindsolveit/entities/block_split.dart' show BlockPart;
import 'package:blindsolveit/entities/cube_state.dart';
import 'package:blindsolveit/entities/letter_scheme.dart';
import 'package:blindsolveit/entities/method.dart';
import 'package:blindsolveit/entities/move.dart';
import 'package:blindsolveit/entities/orientation.dart';
import 'package:blindsolveit/entities/overview_page.dart';
import 'package:blindsolveit/entities/setup_algorithm.dart';
import 'package:blindsolveit/entities/sticker.dart';
import 'package:blindsolveit/entities/tutorial_step.dart';
import 'package:blindsolveit/entities/written_move.dart';
import 'package:blindsolveit/use_cases/old_pochmann_defaults.dart'
    show cornerTargetLetter, edgeTargetLetter;
import 'package:blindsolveit/use_cases/setup_moves_manager.dart';

/// I contenuti della guida dell'app: la panoramica delle schermate
/// ([overviewPages] e [overviewZones]) e i passi del tutorial del metodo Old
/// Pochmann ([tutorialSteps]).
///
/// La panoramica descrive ogni schermata con uno schema di zone, una alla
/// volta in evidenza; i testi delle schermate e delle zone sono in
/// `AppStrings`.
///
/// Il tutorial è fatto sempre con i dati di default del metodo (lettere
/// Speffz, buffer B ed E, setup moves e algoritmi di `old_pochmann_defaults`,
/// cubo tenuto con il bianco in alto e il verde davanti), non con quelli
/// scelti dall'utente: deve spiegare il metodo, non il suo modo di usarlo. Non
/// legge né scrive niente, e non usa il cubo connesso.
///
/// Gli stati d'esempio non sono scritti a mano. Si scelgono le lettere da
/// eseguire e si parte dal cubo risolto con tutte le loro mosse al contrario:
/// eseguendo le lettere nell'ordine del tutorial il cubo torna risolto, e
/// quindi le lettere sono la memo di quello stato.
///
/// Gli esempi sono due:
/// - un esempio *pari*, con due lettere di spigoli (`L`, `R`) e due di angoli
///   (`W`, `D`). Gli effetti fissi delle due T-perm sugli angoli UBR e URF si
///   annullano, e così quelli delle due Y-perm ridotte sugli spigoli UB e UL:
///   non serve la parità. Spiega i primi sette passi;
/// - un esempio *dispari*, con una lettera di spigoli (`L`) e una di angoli
///   (`W`): dopo la T-perm gli angoli UBR e URF restano scambiati, e la
///   Ra-perm li rimette a posto (insieme a UB e UL, che la Y-perm ridotta
///   scambia a sua volta). Spiega gli ultimi tre passi.
///
/// Le lettere hanno tutte setup di sole mosse di faccia (`L'`, `L`, `D'`,
/// `F2`), così la vista 3D può animare le mosse senza convertire wide e
/// rotazioni. Sono scelte perché il setup non si fonda con le mosse
/// dell'algoritmo di scambio: la T-perm comincia con `R` e finisce con `F'`,
/// la Y-perm ridotta comincia e finisce con `R`, e un setup come `R'` o `R`
/// si annullerebbe o si unirebbe a quelle, nascondendo mosse che il passo
/// deve far vedere.
class ContentService {
  /// Le setup moves e gli algoritmi di default, con lo schema Speffz.
  final SetupMovesManager _setupMoves = SetupMovesManager();

  /// Lo schema delle lettere del tutorial.
  final LetterScheme _scheme = LetterScheme.speffz;

  List<TutorialStep>? _tutorialSteps;

  /// Le schermate descritte dalla panoramica, nell'ordine in cui la guida le
  /// elenca. La lista non si può modificare.
  List<OverviewPage> get overviewPages => OverviewPage.values;

  /// Le zone della schermata [page], dall'alto in basso: l'ordine in cui la
  /// guida le spiega. La lista non si può modificare.
  List<OverviewZone> overviewZones(OverviewPage page) =>
      List<OverviewZone>.unmodifiable(page.zones);

  /// Il bersaglio degli spigoli: la lettera D, lo sticker U del pezzo UL.
  static const _edgeTarget = edgeTargetLetter;

  /// Il bersaglio degli angoli: la lettera V, lo sticker D del pezzo DFR.
  static const _cornerTarget = cornerTargetLetter;

  /// Le lettere degli spigoli dell'esempio pari, nell'ordine di esecuzione.
  static const _evenEdgeMemo = ['L', 'R'];

  /// Le lettere degli angoli dell'esempio pari, nell'ordine di esecuzione.
  static const _evenCornerMemo = ['W', 'D'];

  /// La lettera degli spigoli dell'esempio dispari.
  static const _oddEdgeMemo = ['L'];

  /// La lettera degli angoli dell'esempio dispari.
  static const _oddCornerMemo = ['W'];

  /// I passi del tutorial, nell'ordine in cui si mostrano: uno per ogni
  /// valore di [TutorialTopic].
  ///
  /// Ogni passo parte da uno stato e ne descrive le mosse. Gli sticker in
  /// evidenza sono quelli che all'inizio del passo stanno nei posti indicati,
  /// e si seguono mentre le mosse li spostano. Nei passi con più parti di
  /// una lettera (le altre lettere e gli angoli) il setup sceglie il buffer e
  /// lo sticker della lettera, e l'algoritmo il buffer e il bersaglio. Negli
  /// ultimi due passi si sceglie tutto all'inizio del passo, una volta sola:
  /// il buffer e lo sticker della lettera, che la lettera scambia, e i pezzi
  /// interi che l'algoritmo scambia ogni volta senza volerlo. I primi
  /// sette passi si concatenano (la fine di uno è la partenza del successivo) e
  /// l'ultimo di loro finisce con il cubo risolto; gli ultimi tre, sul
  /// secondo esempio, fanno lo stesso. Il primo passo mostra il cubo risolto,
  /// gli altri risolvono lo scramble 1 (dal secondo al settimo) e lo scramble 2
  /// (gli ultimi tre). La lista si calcola alla prima lettura e non si può
  /// modificare.
  List<TutorialStep> get tutorialSteps =>
      _tutorialSteps ??= List<TutorialStep>.unmodifiable(_buildTutorialSteps());

  List<TutorialStep> _buildTutorialSteps() {
    final firstEdge = _letterParts(BlockKind.edge, _evenEdgeMemo[0]);
    final secondEdge = _letterParts(
      BlockKind.edge,
      _evenEdgeMemo[1],
      highlighted: true,
    );
    final firstCorner = _letterParts(
      BlockKind.corner,
      _evenCornerMemo[0],
      highlighted: true,
    );
    final secondCorner = _letterParts(
      BlockKind.corner,
      _evenCornerMemo[1],
      highlighted: true,
    );
    final evenStart = _stateBefore([
      ...firstEdge,
      ...secondEdge,
      ...firstCorner,
      ...secondCorner,
    ]);

    final oddEdge = _letterParts(BlockKind.edge, _oddEdgeMemo[0]);
    final oddCorner = _letterParts(BlockKind.corner, _oddCornerMemo[0]);
    final parity = TutorialPart(
      kind: BlockKind.parity,
      part: BlockPart.algorithm,
      moves: _faceMoves(_setupMoves.parityAlgorithm),
    );
    final oddStart = _stateBefore([...oddEdge, parity, ...oddCorner]);

    final edgeBuffer = Method.oldPochmann.edgeBuffer;
    final cornerBuffer = Method.oldPochmann.cornerBuffer;
    final edgeTarget = _edgePlace(_edgeTarget);
    // I pezzi toccati dagli effetti fissi: gli angoli UBR e URF (lettere B e
    // C) per la T-perm, gli spigoli UB e UL (lettere A e D) per la Y-perm
    // ridotta.
    final sideCorners = [..._cornerPiece('B'), ..._cornerPiece('C')];
    final sideEdges = [..._edgePiece('A'), ..._edgePiece('D')];

    final letters = TutorialStep(
      topic: TutorialTopic.letters,
      start: CubeState.solved,
      highlightedEdges: [edgeBuffer],
      highlightedCorners: [cornerBuffer],
      edgeMemo: _evenEdgeMemo,
      cornerMemo: _evenCornerMemo,
    );
    final buffer = TutorialStep(
      topic: TutorialTopic.buffer,
      scramble: 1,
      start: evenStart,
      highlightedEdges: [
        edgeBuffer,
        for (final letter in _evenEdgeMemo) _edgePlace(letter),
      ],
      highlightedCorners: [
        cornerBuffer,
        for (final letter in _evenCornerMemo) _cornerPlace(letter),
      ],
      edgeMemo: _evenEdgeMemo,
      cornerMemo: _evenCornerMemo,
    );
    final setup = TutorialStep(
      topic: TutorialTopic.setup,
      scramble: 1,
      start: buffer.end,
      parts: [firstEdge[0]],
      highlightedEdges: [_edgePlace(_evenEdgeMemo[0])],
      edgeMemo: _evenEdgeMemo,
      cornerMemo: _evenCornerMemo,
    );
    final swap = TutorialStep(
      topic: TutorialTopic.swap,
      scramble: 1,
      start: setup.end,
      parts: [firstEdge[1]],
      highlightedEdges: [edgeBuffer, edgeTarget],
      edgeMemo: _evenEdgeMemo,
      cornerMemo: _evenCornerMemo,
    );
    final undo = TutorialStep(
      topic: TutorialTopic.undo,
      scramble: 1,
      start: swap.end,
      parts: [firstEdge[2]],
      highlightedEdges: [edgeTarget],
      edgeMemo: _evenEdgeMemo,
      cornerMemo: _evenCornerMemo,
    );
    final repeat = TutorialStep(
      topic: TutorialTopic.repeat,
      scramble: 1,
      start: undo.end,
      parts: secondEdge,
      highlightedEdges: [edgeBuffer, _edgePlace(_evenEdgeMemo[1])],
      edgeMemo: _evenEdgeMemo,
      cornerMemo: _evenCornerMemo,
    );
    final corners = TutorialStep(
      topic: TutorialTopic.corners,
      scramble: 1,
      start: repeat.end,
      parts: [...firstCorner, ...secondCorner],
      highlightedCorners: [cornerBuffer, _cornerPlace(_evenCornerMemo[0])],
      edgeMemo: _evenEdgeMemo,
      cornerMemo: _evenCornerMemo,
    );
    final sideEffects = TutorialStep(
      topic: TutorialTopic.sideEffects,
      scramble: 2,
      start: oddStart,
      parts: oddEdge,
      highlightedEdges: [edgeBuffer, _edgePlace(_oddEdgeMemo[0])],
      highlightedCorners: sideCorners,
      edgeMemo: _oddEdgeMemo,
      cornerMemo: _oddCornerMemo,
    );
    final parityStep = TutorialStep(
      topic: TutorialTopic.parity,
      scramble: 2,
      start: sideEffects.end,
      parts: [parity],
      highlightedEdges: sideEdges,
      highlightedCorners: sideCorners,
      edgeMemo: _oddEdgeMemo,
      cornerMemo: _oddCornerMemo,
    );
    final finish = TutorialStep(
      topic: TutorialTopic.finish,
      scramble: 2,
      start: parityStep.end,
      parts: oddCorner,
      highlightedEdges: sideEdges,
      highlightedCorners: [cornerBuffer, _cornerPlace(_oddCornerMemo[0])],
      edgeMemo: _oddEdgeMemo,
      cornerMemo: _oddCornerMemo,
    );
    return [
      letters,
      buffer,
      setup,
      swap,
      undo,
      repeat,
      corners,
      sideEffects,
      parityStep,
      finish,
    ];
  }

  /// Le tre parti di una [letter] di tipo [kind]: il setup, l'algoritmo
  /// (T-perm per gli spigoli, Y-perm ridotta per gli angoli) e
  /// l'annullamento del setup.
  ///
  /// Con [highlighted] le parti scelgono gli sticker da evidenziare: il setup
  /// il buffer e lo sticker della lettera, l'algoritmo il buffer e il
  /// bersaglio, cioè gli sticker che a quel punto stanno nei loro posti. Il
  /// resto lo fa seguire l'annullamento del setup. Senza, le parti continuano
  /// a seguire gli sticker già in evidenza.
  List<TutorialPart> _letterParts(
    BlockKind kind,
    String letter, {
    bool highlighted = false,
  }) {
    final isEdge = kind == BlockKind.edge;
    final setup = isEdge
        ? _setupMoves.edgeSetup(letter)
        : _setupMoves.cornerSetup(letter);
    if (setup == null) {
      throw ArgumentError('La lettera $letter è uno sticker del buffer');
    }
    final algorithm = isEdge
        ? _setupMoves.edgeAlgorithm
        : _setupMoves.cornerAlgorithm;
    final setupEdges = highlighted && isEdge
        ? [Method.oldPochmann.edgeBuffer, _edgePlace(letter)]
        : const <EdgeSticker>[];
    final setupCorners = highlighted && !isEdge
        ? [Method.oldPochmann.cornerBuffer, _cornerPlace(letter)]
        : const <CornerSticker>[];
    final swapEdges = highlighted && isEdge
        ? [Method.oldPochmann.edgeBuffer, _edgePlace(_edgeTarget)]
        : const <EdgeSticker>[];
    final swapCorners = highlighted && !isEdge
        ? [Method.oldPochmann.cornerBuffer, _cornerPlace(_cornerTarget)]
        : const <CornerSticker>[];
    return [
      TutorialPart(
        kind: kind,
        part: BlockPart.setup,
        letter: letter,
        moves: _faceMoves(setup),
        highlightedEdges: setupEdges,
        highlightedCorners: setupCorners,
      ),
      TutorialPart(
        kind: kind,
        part: BlockPart.algorithm,
        letter: letter,
        moves: _faceMoves(algorithm),
        highlightedEdges: swapEdges,
        highlightedCorners: swapCorners,
      ),
      TutorialPart(
        kind: kind,
        part: BlockPart.undo,
        letter: letter,
        moves: _faceMoves(setup.inverse),
      ),
    ];
  }

  /// Le mosse di [algorithm] nella forma del cubo. Lancia [StateError] se
  /// contiene mosse che non sono di faccia (wide, strati centrali o
  /// rotazioni): il tutorial le anima una a una e non le converte.
  List<Move> _faceMoves(SetupAlgorithm algorithm) {
    final moves = <Move>[];
    for (final written in algorithm.moves) {
      if (written is! FaceMove) {
        throw StateError('Il tutorial usa solo mosse di faccia, non $written');
      }
      moves.add(Move(written.face, written.turn));
    }
    return moves;
  }

  /// Lo stato da cui, eseguendo le mosse di [parts] in ordine, si arriva al
  /// cubo risolto: il cubo risolto con quelle mosse al contrario.
  CubeState _stateBefore(List<TutorialPart> parts) {
    final moves = [for (final part in parts) ...part.moves];
    return CubeState.solved.applyAll([
      for (final move in moves.reversed) move.inverse,
    ]);
  }

  /// Il posto di spigolo della [letter], per l'orientazione standard.
  EdgeSticker _edgePlace(String letter) =>
      _scheme.edgeWithLetter(letter, Orientation.standard);

  /// Il posto di angolo della [letter], per l'orientazione standard.
  CornerSticker _cornerPlace(String letter) =>
      _scheme.cornerWithLetter(letter, Orientation.standard);

  /// I due posti dello spigolo a cui appartiene la [letter].
  List<EdgeSticker> _edgePiece(String letter) {
    final index = _edgePlace(letter).edgeIndex;
    return [for (var slot = 0; slot < 2; slot++) EdgeSticker.at(index, slot)];
  }

  /// I tre posti dell'angolo a cui appartiene la [letter].
  List<CornerSticker> _cornerPiece(String letter) {
    final index = _cornerPlace(letter).cornerIndex;
    return [for (var slot = 0; slot < 3; slot++) CornerSticker.at(index, slot)];
  }
}
