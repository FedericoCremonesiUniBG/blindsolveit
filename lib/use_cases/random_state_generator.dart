import 'dart:math';

import 'package:blindsolveit/entities/cube_state.dart';

/// Sceglie a caso uno stato valido del cubo, con la stessa probabilità per
/// ciascuno dei 43 252 003 274 489 856 000 stati raggiungibili con le mosse.
///
/// Serve agli scramble a stato casuale: `Cube.scrambled()` di cuber fa solo
/// 20 mosse a caso e non dà stati uniformi. Uno stato si raggiunge con le
/// mosse quando:
/// - angoli e spigoli sono permutazioni con la stessa parità (una mossa di
///   faccia scambia 4 angoli e 4 spigoli, quindi cambia la parità di
///   entrambi);
/// - la somma degli orientamenti degli angoli è multipla di 3;
/// - la somma degli orientamenti degli spigoli è multipla di 2.
///
/// Le estrazioni sono, in quest'ordine:
/// 1. la permutazione degli angoli, mescolata pezzo per pezzo (Fisher-Yates:
///    dal posto 7 al posto 1, si scambia il pezzo del posto i con quello di
///    un posto da 0 a i scelto a caso);
/// 2. la permutazione degli spigoli, allo stesso modo (dal posto 11 al 1);
/// 3. sette orientamenti di angolo, ciascuno 0, 1 o 2;
/// 4. undici orientamenti di spigolo, ciascuno 0 o 1.
///
/// Perché gli stati sono uniformi:
/// - le due permutazioni, mescolate così, sono uniformi e indipendenti. Se
///   hanno parità diversa si scambiano i primi due spigoli. Ogni coppia con
///   la stessa parità si ottiene da due coppie di partenza (da sé stessa, e
///   da quella con i primi due spigoli scambiati), quindi tutte hanno la
///   stessa probabilità;
/// - l'ultimo orientamento di angoli e di spigoli non si estrae: si calcola
///   perché la somma torni multipla di 3 o di 2. Gli altri sono uniformi e
///   indipendenti, quindi ogni lista ammessa ha la stessa probabilità.
final class RandomStateGenerator {
  /// Crea un generatore che estrae i numeri da [random]. Senza, usa un
  /// [Random] proprio; un [Random] con il seme fisso dà sempre gli stessi
  /// stati, utile nei test.
  RandomStateGenerator({Random? random}) : _random = random ?? Random();

  final Random _random;

  /// Uno stato valido scelto a caso.
  CubeState generate() {
    final cornerPermutation = _shuffled(8);
    final edgePermutation = _shuffled(12);
    if (_isOdd(cornerPermutation) != _isOdd(edgePermutation)) {
      final first = edgePermutation[0];
      edgePermutation[0] = edgePermutation[1];
      edgePermutation[1] = first;
    }
    final cornerOrientation = _orientations(count: 8, values: 3);
    final edgeOrientation = _orientations(count: 12, values: 2);
    return CubeState(
      cornerPermutation: cornerPermutation,
      cornerOrientation: cornerOrientation,
      edgePermutation: edgePermutation,
      edgeOrientation: edgeOrientation,
    );
  }

  /// I numeri da 0 a [count] - 1 in un ordine scelto a caso.
  List<int> _shuffled(int count) {
    final pieces = List<int>.generate(count, (i) => i);
    for (var i = count - 1; i > 0; i--) {
      final j = _random.nextInt(i + 1);
      final moved = pieces[i];
      pieces[i] = pieces[j];
      pieces[j] = moved;
    }
    return pieces;
  }

  /// Gli orientamenti di [count] pezzi, ciascuno da 0 a [values] - 1: tutti
  /// scelti a caso tranne l'ultimo, che fa tornare la somma multipla di
  /// [values].
  List<int> _orientations({required int count, required int values}) {
    final chosen = [for (var i = 1; i < count; i++) _random.nextInt(values)];
    final sum = chosen.fold(0, (total, value) => total + value);
    return [...chosen, (values - sum % values) % values];
  }

  /// Vero se la [permutation] è dispari: ha un numero dispari di coppie
  /// fuori ordine.
  static bool _isOdd(List<int> permutation) {
    var inversions = 0;
    for (var i = 0; i < permutation.length; i++) {
      for (var j = i + 1; j < permutation.length; j++) {
        if (permutation[i] > permutation[j]) {
          inversions++;
        }
      }
    }
    return inversions.isOdd;
  }
}
