import 'package:blindsolveit/entities/cube_state.dart';
import 'package:blindsolveit/entities/letter_scheme.dart';
import 'package:blindsolveit/entities/orientation.dart';
import 'package:blindsolveit/entities/sticker.dart';
import 'package:blindsolveit/entities/sticker_placement.dart';

/// Il piano di una solve con il metodo Old Pochmann: dallo stato del cubo
/// ricava le lettere da memorizzare.
///
/// Calcola la memo degli spigoli ([edgeMemo]) e quella degli angoli
/// ([cornerMemo]) e dice se serve la parità ([needsParity]). Le sequenze
/// alternative arrivano con le card seguenti.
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
  SolutionPlanner({
    required this.scheme,
    required this.orientation,
    this.edgeBuffer = 'B',
    this.cornerBuffer = 'E',
  }) : _edgeBufferPlace = _edgeNumber(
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
  List<String> edgeMemo(CubeState state) {
    // Per ogni posto, il posto in cui lo sticker che ci si trova deve stare.
    final stickerAt = [
      for (var place = 0; place < _stickerCount; place++)
        _edgeNumber(state.edgeStickerAt(_edgePlace(place))),
    ];
    final targets = _trace(
      stickerAt,
      _edgeBufferPlace,
      _edgePlacesByLetter,
      _stickersPerEdge,
    );
    return [
      for (final target in targets)
        scheme.letterOfEdge(_edgePlace(target), orientation),
    ];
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
  List<String> cornerMemo(CubeState state) {
    // Per ogni posto, il posto in cui lo sticker che ci si trova deve stare.
    final stickerAt = [
      for (var place = 0; place < _stickerCount; place++)
        _cornerNumber(state.cornerStickerAt(_cornerPlace(place))),
    ];
    final targets = _trace(
      stickerAt,
      _cornerBufferPlace,
      _cornerPlacesByLetter,
      _stickersPerCorner,
    );
    return [
      for (final target in targets)
        scheme.letterOfCorner(_cornerPlace(target), orientation),
    ];
  }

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

  /// I posti bersaglio delle lettere, nell'ordine in cui vanno eseguite.
  ///
  /// [stickerAt] dice, per ogni posto, il posto in cui deve stare lo sticker
  /// che ci si trova; viene modificato man mano che le lettere si eseguono.
  /// [buffer] è il posto del buffer, [placesByLetter] i posti nell'ordine
  /// delle lettere e [perPiece] gli sticker di un pezzo (2 o 3).
  static List<int> _trace(
      List<int> stickerAt,
      int buffer,
      List<int> placesByLetter,
      int perPiece,
      ) {
    final targets = <int>[];
    while (true) {
      var target = stickerAt[buffer];
      if (_samePiece(target, buffer, perPiece)) {
        final opening = _firstMisplaced(
          stickerAt,
          buffer,
          placesByLetter,
          perPiece,
        );
        if (opening == null) {
          break;
        }
        target = opening;
      }
      targets.add(target);
      for (var step = 0; step < perPiece; step++) {
        final from = _shifted(buffer, step, perPiece);
        final to = _shifted(target, step, perPiece);
        _swap(stickerAt, from, to);
      }
    }
    return targets;
  }

  /// Il primo posto, nell'ordine delle lettere, che ha uno sticker fuori
  /// posto e non è del pezzo del buffer. Null se non ce ne sono.
  static int? _firstMisplaced(
      List<int> stickerAt,
      int buffer,
      List<int> placesByLetter,
      int perPiece,
      ) {
    for (final place in placesByLetter) {
      if (!_samePiece(place, buffer, perPiece) && stickerAt[place] != place) {
        return place;
      }
    }
    return null;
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