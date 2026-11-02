import 'package:blindsolveit/entities/cube_state.dart';
import 'package:blindsolveit/entities/letter_scheme.dart';
import 'package:blindsolveit/entities/orientation.dart';
import 'package:blindsolveit/entities/sticker.dart';
import 'package:blindsolveit/entities/sticker_placement.dart';

/// Il piano di una solve con il metodo Old Pochmann: dallo stato del cubo
/// ricava le lettere da memorizzare.
///
/// Per ora calcola la memo degli spigoli ([edgeMemo]). Angoli, parità e
/// sequenze alternative arrivano con le card seguenti.
///
/// Le lettere sono quelle che vede l'utente, che tiene il cubo come dice
/// [orientation]; lo stato invece è dato con i nomi delle facce del cubo.
final class SolutionPlanner {
  /// Crea un pianificatore per l'[scheme] e l'[orientation] dati.
  ///
  /// [edgeBuffer] è la lettera dello sticker del buffer degli spigoli: quello
  /// che l'algoritmo scambia con il bersaglio. Nel metodo Old Pochmann è B,
  /// lo sticker U dello spigolo UR, perché la T-perm scambia UR con UL. Lancia
  /// [ArgumentError] se la lettera non è nello schema.
  SolutionPlanner({
    required this.scheme,
    required this.orientation,
    this.edgeBuffer = 'B',
  }) : _edgeBufferPlace = _number(
    scheme.edgeWithLetter(edgeBuffer, orientation),
  ),
        _edgePlacesByLetter = [
          for (final letter in scheme.letters)
            _number(scheme.edgeWithLetter(letter, orientation)),
        ];

  /// Lo schema delle lettere.
  final LetterScheme scheme;

  /// Come l'utente tiene il cubo.
  final Orientation orientation;

  /// La lettera dello sticker del buffer degli spigoli.
  final String edgeBuffer;

  /// Il numero del posto del buffer (vedi [_number]).
  final int _edgeBufferPlace;

  /// I numeri dei 24 posti di spigolo nell'ordine delle lettere dello schema.
  final List<int> _edgePlacesByLetter;

  /// Gli sticker di spigolo, due per ognuno dei dodici spigoli.
  static const _edgeStickerCount = 24;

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
      for (var place = 0; place < _edgeStickerCount; place++)
        _number(state.edgeStickerAt(_place(place))),
    ];
    final targets = <int>[];
    while (true) {
      var target = stickerAt[_edgeBufferPlace];
      if (_sameEdge(target, _edgeBufferPlace)) {
        final opening = _firstMisplaced(stickerAt);
        if (opening == null) {
          break;
        }
        target = opening;
      }
      targets.add(target);
      _swap(stickerAt, _edgeBufferPlace, target);
      _swap(stickerAt, _otherSticker(_edgeBufferPlace), _otherSticker(target));
    }
    return [
      for (final target in targets)
        scheme.letterOfEdge(_place(target), orientation),
    ];
  }

  /// Il primo posto, nell'ordine delle lettere, che ha uno sticker fuori
  /// posto e non è del pezzo del buffer. Null se non ce ne sono.
  int? _firstMisplaced(List<int> stickerAt) {
    for (final place in _edgePlacesByLetter) {
      if (!_sameEdge(place, _edgeBufferPlace) && stickerAt[place] != place) {
        return place;
      }
    }
    return null;
  }

  /// Il numero del posto di spigolo di [sticker], da 0 a 23: due per ogni
  /// spigolo, nell'ordine di Kociemba, prima lo sticker 0 e poi l'1.
  static int _number(EdgeSticker sticker) =>
      sticker.edgeIndex * 2 + sticker.slot;

  /// Il posto di spigolo con il numero dato (l'inverso di [_number]).
  static EdgeSticker _place(int number) =>
      EdgeSticker.at(number ~/ 2, number % 2);

  /// Il numero dell'altro sticker dello stesso spigolo.
  static int _otherSticker(int number) => number ^ 1;

  /// Vero se i due posti sono dello stesso spigolo.
  static bool _sameEdge(int a, int b) => a ~/ 2 == b ~/ 2;

  /// Scambia i due elementi della lista.
  static void _swap(List<int> list, int a, int b) {
    final saved = list[a];
    list[a] = list[b];
    list[b] = saved;
  }
}