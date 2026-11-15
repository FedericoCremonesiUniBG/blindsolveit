import 'package:blindsolveit/entities/cube_state.dart';
import 'package:blindsolveit/entities/letter_scheme.dart';
import 'package:blindsolveit/entities/method.dart';
import 'package:blindsolveit/entities/move_sequence.dart';
import 'package:blindsolveit/entities/orientation.dart';
import 'package:blindsolveit/entities/setup_algorithm.dart';
import 'package:blindsolveit/entities/sticker.dart';
import 'package:blindsolveit/entities/sticker_placement.dart';
import 'package:blindsolveit/use_cases/setup_moves_manager.dart';

/// Il piano di una solve con il metodo Old Pochmann: dallo stato del cubo
/// ricava le lettere da memorizzare e le mosse di ogni lettera.
///
/// Calcola la memo degli spigoli ([edgeMemo]) e quella degli angoli
/// ([cornerMemo]) e dice se serve la parità ([needsParity]). Dà anche tutte
/// le memo plausibili ([plausibleEdgeMemos] e [plausibleCornerMemos]), cioè
/// quelle che un utente può aver ricavato aprendo i cicli in modo diverso, e
/// controlla se una memo è plausibile ([isPlausibleEdgeMemo] e
/// [isPlausibleCornerMemo]): servono a SolveAnalyzer per non scambiare per un
/// errore una memo corretta ma diversa da quella canonica.
///
/// Le memo plausibili possono essere miliardi, quindi per confrontarle con
/// quella di un utente non si elencano: [edgeTrace] e [cornerTrace] danno il
/// punto di partenza per percorrerle una lettera alla volta ([MemoTrace]).
///
/// Per ogni lettera dà poi le mosse da eseguire nella forma del cubo
/// ([edgeSequence] e [cornerSequence], con [edgeShortcutSequences] per le
/// scorciatoie e [paritySequences] per la parità): setup, algoritmo e
/// annullamento del setup si convertono in una volta sola, a partire da
/// [orientation].
///
/// Le lettere sono quelle che vede l'utente, che tiene il cubo come dice
/// [orientation]; lo stato invece è dato con i nomi delle facce del cubo.
///
/// Le regole fondamentali di Old Pochmann su cui si basa, verificate con un
/// modello fisico del cubo:
/// - ogni lettera degli spigoli è una T-perm completa
///   (`R U R' U' R' F R2 U' R' U' R U R' F'`), preceduta da un setup e seguita
///   dal suo annullamento. Scambia il buffer B (lo sticker U di UR) con il
///   bersaglio D (lo sticker U di UL), dove il setup porta lo sticker della
///   lettera;
/// - ogni lettera degli angoli è una Y-perm senza la prima e l'ultima mossa
///   (`R U' R' U' R U R' F' R U R' U' R' F R`), con setup e annullamento.
///   Scambia il buffer E (lo sticker L di LBU) con il bersaglio V (lo sticker
///   D di DFR);
/// - la T-perm scambia anche, ogni volta e senza volerlo, gli angoli UBR e
///   URF; la Y-perm ridotta scambia anche gli spigoli UB e UL;
/// - con un numero dispari di lettere quelle coppie restano scambiate: si
///   esegue allora la Ra-perm (`R U' R' U' R U R D R' U' R D' R' U2 R' U'`),
///   che scambia proprio quelle due coppie e le rimette a posto;
/// - le memo si fanno sempre prima di eseguire qualsiasi lettera, sullo stato
///   di partenza e in un ordine qualsiasi. Poi si eseguono spigoli e angoli,
///   in un ordine qualsiasi, con l'eventuale parità in mezzo.
final class SolutionPlanner {
  /// Crea un pianificatore per l'[scheme] e l'[orientation] dati.
  ///
  /// [edgeBuffer] e [cornerBuffer] sono le lettere dello sticker del buffer
  /// degli spigoli e di quello degli angoli: quelli che l'algoritmo scambia
  /// con il bersaglio. Nel metodo Old Pochmann sono B, lo sticker U dello
  /// spigolo UR (la T-perm scambia UR con UL), ed E, lo sticker L dell'angolo
  /// LBU (la Y-perm ridotta scambia LBU con DFR). Lancia [ArgumentError] se
  /// una lettera non è nello schema.
  ///
  /// [setupMoves] dà setup moves e algoritmi per le sequenze delle lettere;
  /// senza, si usano quelli di default per lo stesso [scheme].
  SolutionPlanner({
    required this.scheme,
    required this.orientation,
    this.edgeBuffer = 'B',
    this.cornerBuffer = 'E',
    SetupMovesManager? setupMoves,
  }) : setupMoves = setupMoves ?? SetupMovesManager(scheme: scheme),
       _edgeBufferPlace = _edgeNumber(
         scheme.edgeWithLetter(edgeBuffer, orientation),
       ),
       _edgePlacesByLetter = [
         for (final letter in scheme.letters)
           _edgeNumber(scheme.edgeWithLetter(letter, orientation)),
       ],
       _cornerBufferPlace = _cornerNumber(
         scheme.cornerWithLetter(cornerBuffer, orientation),
       ),
       _cornerPlacesByLetter = [
         for (final letter in scheme.letters)
           _cornerNumber(scheme.cornerWithLetter(letter, orientation)),
       ];

  /// Lo schema delle lettere.
  final LetterScheme scheme;

  /// Come l'utente tiene il cubo.
  final Orientation orientation;

  /// La lettera dello sticker del buffer degli spigoli.
  final String edgeBuffer;

  /// La lettera dello sticker del buffer degli angoli.
  final String cornerBuffer;

  /// Le setup moves e gli algoritmi da cui nascono le sequenze delle lettere.
  final SetupMovesManager setupMoves;

  /// Il numero del posto del buffer degli spigoli (vedi [_edgeNumber]).
  final int _edgeBufferPlace;

  /// I numeri dei 24 posti di spigolo nell'ordine delle lettere dello schema.
  final List<int> _edgePlacesByLetter;

  /// Il numero del posto del buffer degli angoli (vedi [_cornerNumber]).
  final int _cornerBufferPlace;

  /// I numeri dei 24 posti di angolo nell'ordine delle lettere dello schema.
  final List<int> _cornerPlacesByLetter;

  /// Gli sticker di un pezzo: due per uno spigolo, tre per un angolo.
  static const _stickersPerEdge = 2;
  static const _stickersPerCorner = 3;

  /// Gli sticker di spigolo (dodici spigoli per due) e di angolo (otto angoli
  /// per tre): sono 24 in entrambi i casi.
  static const _stickerCount = 24;

  /// Le lettere da memorizzare per gli spigoli di [state], nell'ordine in cui
  /// vanno eseguite.
  ///
  /// Ogni lettera è un posto di spigolo e vuol dire: scambiare il pezzo del
  /// buffer con il pezzo che sta in quel posto (setup, algoritmo e
  /// annullamento del setup). Lo scambio porta lo sticker del buffer nel
  /// posto della lettera e, insieme, l'altro sticker del buffer nell'altro
  /// sticker di quel pezzo; lo stesso, a rovescio, per il pezzo del bersaglio.
  ///
  /// Si procede così:
  ///
  /// 1. Si guarda quale sticker sta nel buffer. La sua lettera è quella del
  ///    posto in cui lo sticker deve stare, ed è la lettera da memorizzare.
  ///    Dopo lo scambio quel pezzo è al suo posto, girato nel modo giusto, e
  ///    nel buffer arriva il pezzo che stava nel posto della lettera.
  /// 2. Quando nel buffer arriva uno sticker del pezzo del buffer stesso, il
  ///    ciclo è chiuso e non c'è niente da eseguire. Se restano spigoli fuori
  ///    posto, un nuovo ciclo si apre con la lettera più bassa tra gli
  ///    sticker fuori posto (esclusi quelli del buffer): il pezzo del buffer
  ///    va nel posto di quella lettera e si riprende dal punto 1. Il ciclo si
  ///    chiude quando il pezzo del buffer torna nel buffer: se nessuno spigolo
  ///    è capovolto, succede quando l'ultima lettera ripete quella di
  ///    apertura.
  /// 3. Senza spigoli fuori posto la memo è finita.
  ///
  /// Un cubo con gli spigoli a posto dà la memo vuota.
  ///
  /// Gli spigoli capovolti seguono la stessa regola, perché si lavora sugli
  /// sticker:
  /// - uno spigolo capovolto al suo posto vuole due lettere, i suoi due
  ///   sticker, la più bassa per prima; la coppia capovolge anche il buffer
  ///   (o lo rimette a posto, se era capovolto), e poiché i capovolti sono in
  ///   numero pari alla fine il buffer è a posto;
  /// - il buffer capovolto al suo posto non ha lettere, ma conta come ciclo
  ///   chiuso e il ciclo successivo si apre come sopra;
  /// - in un ciclo con capovolti l'ultima lettera può essere l'altro sticker
  ///   del pezzo di apertura, invece di ripeterne la lettera.
  ///
  /// In tutto, ogni ciclo di pezzi fuori dal buffer vuole una lettera in più
  /// dei suoi pezzi (anche un pezzo solo, se è capovolto) e il ciclo del
  /// buffer una in meno, qualunque sia la torsione del ciclo.
  ///
  /// È la prima delle memo di [plausibleEdgeMemos].
  List<String> edgeMemo(CubeState state) => plausibleEdgeMemos(state).first;

  /// Tutte le memo degli spigoli plausibili per [state], una dopo l'altra,
  /// cominciando da [edgeMemo].
  ///
  /// Sono le memo che si ottengono aprendo i cicli in modo diverso (punto 2
  /// di [edgeMemo]): ogni volta che il pezzo del buffer è nel buffer e restano
  /// spigoli fuori posto, il ciclo successivo si può aprire con uno
  /// qualsiasi dei loro sticker, non solo con quello di lettera più bassa. Le
  /// altre lettere sono obbligate. Così si coprono i diversi ordini dei
  /// cicli, il pezzo e lo sticker con cui si apre ciascuno e il modo di
  /// chiuderlo. Tutte hanno lo stesso numero di lettere e mettono a posto gli
  /// spigoli.
  ///
  /// L'elenco si genera man mano che lo si legge: con molti cicli o molti
  /// pezzi capovolti le sequenze possono essere migliaia (con tutti gli
  /// spigoli capovolti sono più di 80 miliardi), quindi di solito conviene
  /// prenderne solo quante ne servono (`take`) o usare [isPlausibleEdgeMemo].
  /// Escono in ordine di lettera di apertura.
  Iterable<List<String>> plausibleEdgeMemos(CubeState state) {
    final targets = _plausibleTargets(
      _edgeStickers(state),
      _edgeBufferPlace,
      _edgePlacesByLetter,
      _stickersPerEdge,
    );
    return targets.map(
      (places) => [
        for (final place in places)
          scheme.letterOfEdge(_edgePlace(place), orientation),
      ],
    );
  }

  /// Vero se [letters] è una delle memo di [plausibleEdgeMemos] per [state].
  ///
  /// Non genera l'elenco: segue le lettere. Se nel buffer c'è il pezzo di uno
  /// spigolo da mettere a posto, la lettera deve essere quella del posto in
  /// cui deve stare; se il pezzo del buffer è nel buffer, può essere una
  /// lettera qualsiasi di un posto fuori posto. Alla fine non devono restare
  /// spigoli fuori posto. Una lettera che non è nello schema rende la memo
  /// non plausibile.
  bool isPlausibleEdgeMemo(CubeState state, List<String> letters) {
    if (letters.any((letter) => !scheme.letters.contains(letter))) {
      return false;
    }
    return _isPlausible(
      _edgeStickers(state),
      _edgeBufferPlace,
      _edgePlacesByLetter,
      _stickersPerEdge,
      [
        for (final letter in letters)
          _edgeNumber(scheme.edgeWithLetter(letter, orientation)),
      ],
    );
  }

  /// Le lettere da memorizzare per gli angoli di [state], nell'ordine in cui
  /// vanno eseguite.
  ///
  /// Funziona come [edgeMemo], con tre sticker per pezzo invece di due. Lo
  /// scambio porta lo sticker del buffer nel posto della lettera e, in senso
  /// orario, il secondo e il terzo sticker del buffer nel secondo e nel terzo
  /// sticker del pezzo bersaglio (sempre in senso orario, a partire dal posto
  /// della lettera). Così un angolo si rimette al suo posto girato nel modo
  /// giusto.
  ///
  /// Un angolo girato al suo posto vuole due lettere, come uno spigolo
  /// capovolto, e il buffer girato al suo posto non ha lettere: lo rimettono
  /// a posto le lettere degli altri angoli girati, perché la somma delle
  /// rotazioni di tutti gli angoli è sempre un multiplo di tre. Il numero di
  /// lettere segue la stessa regola degli spigoli: ogni ciclo di pezzi fuori
  /// dal buffer vuole una lettera in più dei suoi pezzi, il ciclo del buffer
  /// una in meno.
  ///
  /// È la prima delle memo di [plausibleCornerMemos].
  List<String> cornerMemo(CubeState state) => plausibleCornerMemos(state).first;

  /// Tutte le memo degli angoli plausibili per [state], una dopo l'altra,
  /// cominciando da [cornerMemo]. Valgono le stesse regole di
  /// [plausibleEdgeMemos], con tre sticker per pezzo: ogni apertura può
  /// usare uno qualsiasi degli sticker fuori posto.
  Iterable<List<String>> plausibleCornerMemos(CubeState state) {
    final targets = _plausibleTargets(
      _cornerStickers(state),
      _cornerBufferPlace,
      _cornerPlacesByLetter,
      _stickersPerCorner,
    );
    return targets.map(
      (places) => [
        for (final place in places)
          scheme.letterOfCorner(_cornerPlace(place), orientation),
      ],
    );
  }

  /// Vero se [letters] è una delle memo di [plausibleCornerMemos] per
  /// [state]. Funziona come [isPlausibleEdgeMemo].
  bool isPlausibleCornerMemo(CubeState state, List<String> letters) {
    if (letters.any((letter) => !scheme.letters.contains(letter))) {
      return false;
    }
    return _isPlausible(
      _cornerStickers(state),
      _cornerBufferPlace,
      _cornerPlacesByLetter,
      _stickersPerCorner,
      [
        for (final letter in letters)
          _cornerNumber(scheme.cornerWithLetter(letter, orientation)),
      ],
    );
  }

  /// Il punto di partenza per percorrere le memo plausibili degli spigoli di
  /// [state] una lettera alla volta, senza elencarle (vedi [MemoTrace]).
  ///
  /// I percorsi che arrivano alla fine sono esattamente le memo di
  /// [plausibleEdgeMemos].
  MemoTrace edgeTrace(CubeState state) => MemoTrace._(
    _edgeStickers(state),
    _edgeBufferPlace,
    _edgePlacesByLetter,
    scheme.letters,
    _stickersPerEdge,
  );

  /// Come [edgeTrace], per le memo plausibili degli angoli di [state].
  MemoTrace cornerTrace(CubeState state) => MemoTrace._(
    _cornerStickers(state),
    _cornerBufferPlace,
    _cornerPlacesByLetter,
    scheme.letters,
    _stickersPerCorner,
  );

  /// Vero se il piano ha bisogno dell'algoritmo di parità, cioè se i pezzi
  /// degli spigoli sono in una permutazione dispari.
  ///
  /// Quando è dispari, anche le lettere degli spigoli e quelle degli angoli
  /// sono in numero dispari: le T-perm lasciano scambiati UBR e URF, le
  /// Y-perm ridotte lasciano scambiati UB e UL, e la Ra-perm va eseguita tra
  /// l'esecuzione degli spigoli e quella degli angoli. In uno stato
  /// raggiungibile con le mosse gli angoli hanno la stessa parità degli
  /// spigoli, quindi basta guardare i secondi.
  bool needsParity(CubeState state) {
    final permutation = state.edgePermutation;
    final seen = <int>{};
    var cycles = 0;
    for (var start = 0; start < permutation.length; start++) {
      if (seen.contains(start)) {
        continue;
      }
      cycles++;
      var position = start;
      while (seen.add(position)) {
        position = permutation[position];
      }
    }
    return (permutation.length - cycles).isOdd;
  }

  /// Le mosse della [letter] degli spigoli nella forma del cubo: il setup, la
  /// T-perm e l'annullamento del setup, convertiti tutti insieme a partire da
  /// [orientation].
  ///
  /// Si converte la sequenza intera e non un pezzo alla volta perché le wide e
  /// le rotazioni del setup cambiano i nomi delle mosse che seguono: con il
  /// setup `Lw2 D' L2` la T-perm arriva dal cubo con altre facce rispetto a
  /// quelle scritte. Alla fine il cubo è tornato come all'inizio, perché
  /// l'annullamento del setup rifà al contrario anche le sue rotazioni:
  /// [MoveSequence.end] è [orientation].
  ///
  /// La sequenza è letterale, senza semplificazioni: `F R'` seguita da
  /// `R U' ...` dà `R'` e `R` uno dopo l'altro, come li comunica il cubo.
  ///
  /// Lancia [ArgumentError] se la lettera non è nello schema o se è uno
  /// sticker del buffer, che non si scambia con se stesso. Lancia
  /// [StateError] se il buffer degli spigoli non è quello di Old Pochmann: i
  /// setup e gli algoritmi di [setupMoves] sono scritti per quello.
  MoveSequence edgeSequence(String letter) {
    _checkEdgeBuffer();
    final setup = setupMoves.edgeSetup(letter);
    if (setup == null) {
      throw ArgumentError('La lettera $letter è uno sticker del buffer');
    }
    return _sequence(setup, setupMoves.edgeAlgorithm);
  }

  /// Le mosse della [letter] degli angoli nella forma del cubo: il setup, la
  /// Y-perm senza la prima e l'ultima mossa e l'annullamento del setup,
  /// convertiti tutti insieme (vedi [edgeSequence]).
  ///
  /// Lancia [ArgumentError] se la lettera non è nello schema o se è uno
  /// sticker del buffer. Lancia [StateError] se il buffer degli angoli non è
  /// quello di Old Pochmann.
  MoveSequence cornerSequence(String letter) {
    _checkCornerBuffer();
    final setup = setupMoves.cornerSetup(letter);
    if (setup == null) {
      throw ArgumentError('La lettera $letter è uno sticker del buffer');
    }
    return _sequence(setup, setupMoves.cornerAlgorithm);
  }

  /// Le mosse delle scorciatoie della [letter] degli spigoli nella forma del
  /// cubo: gli algoritmi che scambiano il buffer direttamente con la lettera,
  /// senza setup (in Speffz le J-perm per A e per C). La prima è quella
  /// predefinita. La lista è vuota se per la lettera non ce ne sono.
  ///
  /// Lancia [ArgumentError] se la lettera non è nello schema. Lancia
  /// [StateError] se il buffer degli spigoli non è quello di Old Pochmann.
  List<MoveSequence> edgeShortcutSequences(String letter) {
    _checkEdgeBuffer();
    return List<MoveSequence>.unmodifiable([
      for (final shortcut in setupMoves.edgeShortcuts(letter))
        shortcut.toMoveSequence(start: orientation),
    ]);
  }

  /// Le mosse degli algoritmi di parità nella forma del cubo, il primo è
  /// quello predefinito. Si eseguono quando le lettere sono in numero
  /// dispari ([needsParity]).
  ///
  /// Lancia [StateError] se i buffer non sono quelli di Old Pochmann.
  List<MoveSequence> paritySequences() {
    _checkEdgeBuffer();
    _checkCornerBuffer();
    return List<MoveSequence>.unmodifiable([
      for (final algorithm in setupMoves.parityAlgorithms)
        algorithm.toMoveSequence(start: orientation),
    ]);
  }

  /// Setup, [algorithm] e annullamento del setup, convertiti in una volta.
  MoveSequence _sequence(SetupAlgorithm setup, SetupAlgorithm algorithm) {
    return SetupAlgorithm([
      ...setup.moves,
      ...algorithm.moves,
      ...setup.inverse.moves,
    ]).toMoveSequence(start: orientation);
  }

  /// Lancia [StateError] se [edgeBuffer] non è lo sticker del buffer degli
  /// spigoli di Old Pochmann, per cui sono scritti setup e algoritmi.
  void _checkEdgeBuffer() {
    final buffer = scheme.edgeWithLetter(edgeBuffer, Orientation.standard);
    if (buffer != Method.oldPochmann.edgeBuffer) {
      throw StateError(
        'Il buffer degli spigoli è $edgeBuffer ($buffer), ma setup e '
        'algoritmi sono scritti per quello di Old Pochmann '
        '(${Method.oldPochmann.edgeBuffer})',
      );
    }
  }

  /// Lancia [StateError] se [cornerBuffer] non è lo sticker del buffer degli
  /// angoli di Old Pochmann, per cui sono scritti setup e algoritmi.
  void _checkCornerBuffer() {
    final buffer = scheme.cornerWithLetter(cornerBuffer, Orientation.standard);
    if (buffer != Method.oldPochmann.cornerBuffer) {
      throw StateError(
        'Il buffer degli angoli è $cornerBuffer ($buffer), ma setup e '
        'algoritmi sono scritti per quello di Old Pochmann '
        '(${Method.oldPochmann.cornerBuffer})',
      );
    }
  }

  /// Per ogni posto di spigolo, il posto in cui deve stare lo sticker che ci
  /// si trova in [state].
  static List<int> _edgeStickers(CubeState state) => [
    for (var place = 0; place < _stickerCount; place++)
      _edgeNumber(state.edgeStickerAt(_edgePlace(place))),
  ];

  /// Per ogni posto di angolo, il posto in cui deve stare lo sticker che ci si
  /// trova in [state].
  static List<int> _cornerStickers(CubeState state) => [
    for (var place = 0; place < _stickerCount; place++)
      _cornerNumber(state.cornerStickerAt(_cornerPlace(place))),
  ];

  /// Le sequenze di posti bersaglio plausibili, una dopo l'altra: la prima è
  /// quella che apre sempre con la lettera più bassa.
  ///
  /// [stickerAt] dice, per ogni posto, il posto in cui deve stare lo sticker
  /// che ci si trova (non viene modificato). [buffer] è il posto del buffer,
  /// [placesByLetter] i posti nell'ordine delle lettere e [perPiece] gli
  /// sticker di un pezzo (2 o 3).
  static Iterable<List<int>> _plausibleTargets(
    List<int> stickerAt,
    int buffer,
    List<int> placesByLetter,
    int perPiece,
  ) {
    return _continueTrace(
      List<int>.of(stickerAt),
      const <int>[],
      buffer,
      placesByLetter,
      perPiece,
    );
  }

  /// Prosegue una sequenza già cominciata ([done]) sullo stato [stickerAt]:
  /// segue le lettere obbligate e, quando il pezzo del buffer è nel buffer e
  /// restano pezzi fuori posto, si divide in una sequenza per ogni apertura
  /// possibile, nell'ordine delle lettere.
  static Iterable<List<int>> _continueTrace(
    List<int> stickerAt,
    List<int> done,
    int buffer,
    List<int> placesByLetter,
    int perPiece,
  ) sync* {
    final targets = List<int>.of(done);
    while (true) {
      final target = stickerAt[buffer];
      if (!_samePiece(target, buffer, perPiece)) {
        targets.add(target);
        _swapPieces(stickerAt, buffer, target, perPiece);
        continue;
      }
      final openings = _misplaced(stickerAt, buffer, placesByLetter, perPiece);
      if (openings.isEmpty) {
        yield targets;
        return;
      }
      for (final opening in openings) {
        final rest = List<int>.of(stickerAt);
        _swapPieces(rest, buffer, opening, perPiece);
        yield* _continueTrace(
          rest,
          [...targets, opening],
          buffer,
          placesByLetter,
          perPiece,
        );
      }
      return;
    }
  }

  /// Vero se [targets] è una delle sequenze di [_plausibleTargets], senza
  /// generarle: le lettere obbligate devono essere quelle giuste e le aperture
  /// devono essere posti fuori posto.
  static bool _isPlausible(
    List<int> stickerAt,
    int buffer,
    List<int> placesByLetter,
    int perPiece,
    List<int> targets,
  ) {
    final state = List<int>.of(stickerAt);
    for (final wanted in targets) {
      final target = state[buffer];
      if (_samePiece(target, buffer, perPiece)) {
        final openings = _misplaced(state, buffer, placesByLetter, perPiece);
        if (!openings.contains(wanted)) {
          return false;
        }
      } else if (wanted != target) {
        return false;
      }
      _swapPieces(state, buffer, wanted, perPiece);
    }
    return _samePiece(state[buffer], buffer, perPiece) &&
        _misplaced(state, buffer, placesByLetter, perPiece).isEmpty;
  }

  /// I posti con uno sticker fuori posto che non sono del pezzo del buffer,
  /// nell'ordine delle lettere.
  static List<int> _misplaced(
    List<int> stickerAt,
    int buffer,
    List<int> placesByLetter,
    int perPiece,
  ) => [
    for (final place in placesByLetter)
      if (!_samePiece(place, buffer, perPiece) && stickerAt[place] != place)
        place,
  ];

  /// Esegue una lettera su [stickerAt]: scambia il buffer con il bersaglio
  /// e, sticker per sticker, il resto del pezzo del buffer con il resto di
  /// quello del bersaglio.
  static void _swapPieces(
    List<int> stickerAt,
    int buffer,
    int target,
    int perPiece,
  ) {
    for (var step = 0; step < perPiece; step++) {
      final from = _shifted(buffer, step, perPiece);
      final to = _shifted(target, step, perPiece);
      _swap(stickerAt, from, to);
    }
  }

  /// Il numero del posto di spigolo di [sticker], da 0 a 23: due per ogni
  /// spigolo, nell'ordine di Kociemba, prima lo sticker 0 e poi l'1.
  static int _edgeNumber(EdgeSticker sticker) =>
      sticker.edgeIndex * _stickersPerEdge + sticker.slot;

  /// Il posto di spigolo con il numero dato (l'inverso di [_edgeNumber]).
  static EdgeSticker _edgePlace(int number) =>
      EdgeSticker.at(number ~/ _stickersPerEdge, number % _stickersPerEdge);

  /// Il numero del posto di angolo di [sticker], da 0 a 23: tre per ogni
  /// angolo, nell'ordine di Kociemba, poi lo sticker 0, l'1 e il 2.
  static int _cornerNumber(CornerSticker sticker) =>
      sticker.cornerIndex * _stickersPerCorner + sticker.slot;

  /// Il posto di angolo con il numero dato (l'inverso di [_cornerNumber]).
  static CornerSticker _cornerPlace(int number) => CornerSticker.at(
    number ~/ _stickersPerCorner,
    number % _stickersPerCorner,
  );

  /// Vero se i due posti sono dello stesso pezzo.
  static bool _samePiece(int a, int b, int perPiece) =>
      a ~/ perPiece == b ~/ perPiece;

  /// Il posto dello stesso pezzo che segue [place] di [step] sticker, in
  /// senso orario per un angolo. Con [step] 0 è [place] stesso; per uno
  /// spigolo, con [step] 1, è l'altro sticker.
  static int _shifted(int place, int step, int perPiece) =>
      place - place % perPiece + (place % perPiece + step) % perPiece;

  /// Scambia i due elementi della lista.
  static void _swap(List<int> list, int a, int b) {
    final saved = list[a];
    list[a] = list[b];
    list[b] = saved;
  }
}

/// Un punto del percorso di una memo plausibile: le lettere già fatte e, di
/// conseguenza, quelle che possono venire subito dopo.
///
/// Segue le stesse regole di [SolutionPlanner.plausibleEdgeMemos] e di
/// [SolutionPlanner.plausibleCornerMemos], ma un passo alla volta: da un
/// punto si guarda [nextLetters] e con [after] si fa il passo. Se il pezzo del
/// buffer non è nel buffer la lettera è una sola, quella del posto in cui deve
/// stare lo sticker che c'è nel buffer; se è nel buffer il ciclo è chiuso e
/// si può aprire il successivo con una lettera qualsiasi tra quelle dei posti
/// fuori posto. Se non c'è niente fuori posto la memo è finita
/// ([isComplete]).
///
/// Serve a confrontare la memo di un utente con tutte quelle plausibili
/// senza generarle una per una: punti diversi si riconoscono dalla [key], e
/// chi cammina sul grafo dei punti (come `MemoAligner`) può riunire i
/// percorsi che arrivano alla stessa configurazione.
///
/// Un punto non cambia mai: [after] ne dà uno nuovo.
final class MemoTrace {
  MemoTrace._(
    this._stickerAt,
    this._buffer,
    this._placesByLetter,
    this._letters,
    this._perPiece,
  );

  /// Per ogni posto, il posto in cui deve stare lo sticker che ci si trova
  /// (vedi `SolutionPlanner._edgeStickers`).
  final List<int> _stickerAt;

  /// Il posto del buffer.
  final int _buffer;

  /// I posti nell'ordine delle lettere di [_letters].
  final List<int> _placesByLetter;

  /// Le lettere dello schema, nell'ordine di [_placesByLetter].
  final List<String> _letters;

  /// Gli sticker di un pezzo: 2 per gli spigoli, 3 per gli angoli.
  final int _perPiece;

  /// Le lettere che possono venire subito dopo, nell'ordine dello schema.
  ///
  /// Con il pezzo del buffer fuori dal buffer è una sola lettera, obbligata.
  /// Con il pezzo del buffer nel buffer sono le lettere di tutti i posti
  /// fuori posto, esclusi quelli del buffer. Se la memo è finita è vuota.
  late final List<String> nextLetters = List.unmodifiable(_nextLetters());

  /// Vero se la memo è finita: il pezzo del buffer è nel buffer e non ci sono
  /// altri pezzi fuori posto.
  bool get isComplete => nextLetters.isEmpty;

  /// Un testo che è uguale per due punti solo se hanno la stessa
  /// configurazione, cioè se da lì le lettere possibili sono le stesse.
  late final String key = _stickerAt.join(',');

  /// Il punto che si raggiunge facendo la lettera [letter].
  ///
  /// Lancia [ArgumentError] se [letter] non è una delle [nextLetters].
  MemoTrace after(String letter) {
    if (!nextLetters.contains(letter)) {
      throw ArgumentError.value(
        letter,
        'letter',
        'La lettera non può venire adesso: sono ammesse $nextLetters',
      );
    }
    final place = _placesByLetter[_letters.indexOf(letter)];
    final next = List<int>.of(_stickerAt);
    SolutionPlanner._swapPieces(next, _buffer, place, _perPiece);
    return MemoTrace._(next, _buffer, _placesByLetter, _letters, _perPiece);
  }

  /// Le lettere di [nextLetters], prima di renderle non modificabili.
  List<String> _nextLetters() {
    final target = _stickerAt[_buffer];
    if (!SolutionPlanner._samePiece(target, _buffer, _perPiece)) {
      return [_letters[_placesByLetter.indexOf(target)]];
    }
    return [
      for (final place in SolutionPlanner._misplaced(
        _stickerAt,
        _buffer,
        _placesByLetter,
        _perPiece,
      ))
        _letters[_placesByLetter.indexOf(place)],
    ];
  }

  @override
  String toString() => 'MemoTrace(next: $nextLetters)';
}
