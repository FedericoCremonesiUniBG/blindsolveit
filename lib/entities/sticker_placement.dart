import 'package:blindsolveit/entities/cube_state.dart';
import 'package:blindsolveit/entities/sticker.dart';

/// Il legame tra gli sticker e lo stato del cubo: quale sticker si trova in
/// ogni posto e dove si trova ogni sticker.
///
/// Un *posto* è un punto fisso del cubo dove sta uno sticker, per esempio la
/// faccia U del pezzo che sta in ULB. Uno *sticker* è il pezzetto di colore
/// che si sposta con le mosse, nominato dal posto che occupa nel cubo risolto.
/// Per questo posti e sticker hanno lo stesso tipo ([CornerSticker] e
/// [EdgeSticker]) e nel cubo risolto ogni posto contiene lo sticker che porta
/// il suo nome. Dopo le mosse il posto `URF` può contenere, per esempio, lo
/// sticker `FRD`: quello che nel cubo risolto sta sulla faccia F dell'angolo
/// DFR.
///
/// I nomi sono quelli delle facce del cubo (dei centri). Per ottenere le
/// lettere di uno schema, come Speffz, si passa lo sticker a `LetterScheme`
/// insieme all'orientazione dell'utente. I centri non compaiono: non si
/// spostano mai.
///
/// Serve alla memorizzazione del metodo Old Pochmann (quale sticker sta nel
/// posto del buffer, dove si trova quello da portare lì, e così via) e alla
/// verifica delle setup moves (dove finisce lo sticker di una lettera dopo il
/// setup).
extension StickerPlacement on CubeState {
  /// Lo sticker di angolo che si trova nel posto [place].
  ///
  /// Nel posto [place] sta il pezzo che lo stato mette in quella posizione; lo
  /// sticker è quello del pezzo che, girato come dice l'orientamento, arriva
  /// proprio lì.
  CornerSticker cornerStickerAt(CornerSticker place) {
    final position = place.cornerIndex;
    final piece = cornerPermutation[position];
    // Il pezzo girato di `o` terzi di giro ha spostato ogni suo sticker dal
    // posto `p` al posto `p + o`: nel posto `s` c'è quello che era in `s - o`.
    final home = (place.slot - cornerOrientation[position]) % 3;
    return CornerSticker.at(piece, home);
  }

  /// Il posto di angolo in cui si trova lo [sticker].
  ///
  /// È l'inverso di [cornerStickerAt]: cercato il pezzo dello sticker tra le
  /// posizioni, il posto è quello che l'orientamento di quella posizione fa
  /// seguire al posto d'origine dello sticker.
  CornerSticker cornerPlaceOf(CornerSticker sticker) {
    final position = cornerPermutation.indexOf(sticker.cornerIndex);
    final slot = (sticker.slot + cornerOrientation[position]) % 3;
    return CornerSticker.at(position, slot);
  }

  /// Lo sticker di spigolo che si trova nel posto [place].
  ///
  /// Funziona come [cornerStickerAt], con due sticker per pezzo invece di tre.
  EdgeSticker edgeStickerAt(EdgeSticker place) {
    final position = place.edgeIndex;
    final piece = edgePermutation[position];
    final home = (place.slot - edgeOrientation[position]) % 2;
    return EdgeSticker.at(piece, home);
  }

  /// Il posto di spigolo in cui si trova lo [sticker].
  ///
  /// È l'inverso di [edgeStickerAt].
  EdgeSticker edgePlaceOf(EdgeSticker sticker) {
    final position = edgePermutation.indexOf(sticker.edgeIndex);
    final slot = (sticker.slot + edgeOrientation[position]) % 2;
    return EdgeSticker.at(position, slot);
  }
}
