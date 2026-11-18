import 'package:flutter_test/flutter_test.dart';

import 'package:blindsolveit/entities/cube_state.dart';
import 'package:blindsolveit/entities/letter_scheme.dart';
import 'package:blindsolveit/entities/method.dart';
import 'package:blindsolveit/entities/orientation.dart';
import 'package:blindsolveit/entities/setup_algorithm.dart';
import 'package:blindsolveit/entities/sticker.dart';
import 'package:blindsolveit/entities/sticker_placement.dart';
import 'package:blindsolveit/use_cases/setup_moves_manager.dart';

import '../fixtures/sticker_text.dart';

// Verifica automatica delle setup moves e degli algoritmi di default di Old
// Pochmann (card #43 e #44): ogni mossa scritta passa dalla conversione di
// MoveSequence, si esegue su un cubo risolto e si guarda dove finiscono gli
// sticker.
//
// Gli effetti fissi degli algoritmi sono scritti come "posto=sticker": al
// posto indicato c'è lo sticker che nel cubo risolto sta nel posto scritto a
// destra. Vengono da un modello indipendente in Python: gli sticker di un cubo
// fisico in 3D, con i centri e le mosse come rotazioni vere dello strato,
// comprese le wide, quelle dello strato centrale e le rotazioni. Lo stesso
// modello ha controllato tutte le setup, una per una, con le stesse due prove
// di questo file.

/// Dopo la T-perm: gli spigoli UR e UL si scambiano senza capovolgersi.
const _tPermEdges = 'UR=UL RU=LU UL=UR LU=RU';

/// Dopo la T-perm: gli angoli URF e UBR si scambiano senza girarsi. Succede
/// a ogni T-perm, qualunque sia il setup.
const _tPermCorners = 'URF=UBR RFU=BRU FUR=RUB UBR=URF BRU=RFU RUB=FUR';

/// Dopo la Y-perm senza la prima e l'ultima mossa: gli spigoli UB e UL si
/// scambiano senza capovolgersi. Succede a ogni Y-perm ridotta.
const _yPermEdges = 'UB=UL BU=LU UL=UB LU=BU';

/// Dopo la Y-perm senza la prima e l'ultima mossa: gli angoli LBU (il buffer)
/// e DFR (il bersaglio) si scambiano senza girarsi.
const _yPermCorners = 'LBU=DFR BUL=FRD ULB=RDF DFR=LBU FRD=BUL RDF=ULB';

/// Legge gli sticker cambiati scritti come "posto=sticker", separati da
/// spazi.
Map<String, String> _changes(String text) {
  final changes = <String, String>{};
  for (final pair in text.split(' ')) {
    final [place, sticker] = pair.split('=');
    changes[place] = sticker;
  }
  return changes;
}

/// Lo sticker di spigolo che sta sull'altra faccia dello stesso spigolo: da
/// `UR` a `RU`.
String _otherEdgeSticker(String name) => name[1] + name[0];

/// Lo sticker di angolo che segue in senso orario quello dello stesso angolo:
/// da `URF` a `RFU`.
String _nextCornerSticker(String name) => name.substring(1) + name[0];

/// Il secondo sticker dello stesso angolo in senso orario: da `URF` a `FUR`.
String _lastCornerSticker(String name) {
  return name.substring(2) + name.substring(0, 2);
}

/// Cosa cambia quando lo spigolo [place] si scambia con il buffer: i due
/// sticker si scambiano e, con loro, quelli sull'altra faccia dello stesso
/// spigolo.
Map<String, String> _edgeSwap(String buffer, String place) => {
  buffer: place,
  place: buffer,
  _otherEdgeSticker(buffer): _otherEdgeSticker(place),
  _otherEdgeSticker(place): _otherEdgeSticker(buffer),
};

/// Cosa cambia quando l'angolo [place] si scambia con il buffer: i due sticker
/// si scambiano e, con loro, il secondo e il terzo in senso orario.
Map<String, String> _cornerSwap(String buffer, String place) => {
  buffer: place,
  place: buffer,
  _nextCornerSticker(buffer): _nextCornerSticker(place),
  _nextCornerSticker(place): _nextCornerSticker(buffer),
  _lastCornerSticker(buffer): _lastCornerSticker(place),
  _lastCornerSticker(place): _lastCornerSticker(buffer),
};

/// Gli sticker di spigolo che non sono nel loro posto: da "posto" a "sticker".
Map<String, String> _changedEdges(CubeState state) {
  final changed = <String, String>{};
  for (final name in edgeStickerNames) {
    final sticker = '${state.edgeStickerAt(edgeSticker(name))}';
    if (sticker != name) {
      changed[name] = sticker;
    }
  }
  return changed;
}

/// Gli sticker di angolo che non sono nel loro posto: da "posto" a "sticker".
Map<String, String> _changedCorners(CubeState state) {
  final changed = <String, String>{};
  for (final name in cornerStickerNames) {
    final sticker = '${state.cornerStickerAt(cornerSticker(name))}';
    if (sticker != name) {
      changed[name] = sticker;
    }
  }
  return changed;
}

/// Quello che fa [algorithm] su un cubo risolto: gli sticker che cambiano
/// posto e come è tenuto il cubo alla fine.
({Map<String, String> edges, Map<String, String> corners, Orientation end})
_effectOf(SetupAlgorithm algorithm) {
  final sequence = algorithm.toMoveSequence();
  final state = CubeState.solved.applyAll(sequence.cubeMoves);
  return (
    edges: _changedEdges(state),
    corners: _changedCorners(state),
    end: sequence.end,
  );
}

/// Setup, [algorithm] e annullamento del setup, come una sola sequenza.
SetupAlgorithm _withSetup(SetupAlgorithm setup, SetupAlgorithm algorithm) {
  return SetupAlgorithm([
    ...setup.moves,
    ...algorithm.moves,
    ...setup.inverse.moves,
  ]);
}

/// Il posto di spigolo che l'utente vede in [place] (nei nomi delle sue
/// facce), scritto con i nomi delle facce del cubo tenuto in [held].
EdgeSticker _edgePlaceIn(EdgeSticker place, Orientation held) {
  return EdgeSticker(
    held.cubeFaceAt(place.face),
    held.cubeFaceAt(place.second),
  );
}

/// Il posto di angolo che l'utente vede in [place], con i nomi delle facce
/// del cubo tenuto in [held].
CornerSticker _cornerPlaceIn(CornerSticker place, Orientation held) {
  return CornerSticker(
    held.cubeFaceAt(place.face),
    held.cubeFaceAt(place.second),
    held.cubeFaceAt(place.third),
  );
}

void main() {
  final scheme = LetterScheme.speffz;
  final method = Method.oldPochmann;
  final manager = SetupMovesManager();
  const standard = Orientation.standard;
  final edgeBuffer = '${method.edgeBuffer}';
  final cornerBuffer = '${method.cornerBuffer}';

  // Le lettere con un setup: tutte tranne gli sticker del buffer.
  final edgeLetters = [
    for (final letter in scheme.letters)
      if (manager.edgeSetup(letter) != null) letter,
  ];
  final cornerLetters = [
    for (final letter in scheme.letters)
      if (manager.cornerSetup(letter) != null) letter,
  ];

  test('le lettere verificate sono 22 per gli spigoli e 21 per gli angoli', () {
    expect(edgeLetters, hasLength(22));
    expect(cornerLetters, hasLength(21));
  });

  group('setup degli spigoli', () {
    for (final letter in edgeLetters) {
      final setup = manager.edgeSetup(letter)!;
      final place = '${scheme.edgeWithLetter(letter, standard)}';

      test('$letter ($place): "$setup" porta lo sticker nel bersaglio', () {
        final sequence = setup.toMoveSequence();
        final state = CubeState.solved.applyAll(sequence.cubeMoves);
        final target = _edgePlaceIn(method.edgeTarget, sequence.end);
        expect(
          state.edgeStickerAt(target),
          scheme.edgeWithLetter(letter, standard),
        );
      });

      test('$letter ($place): setup, T-perm e annullamento scambiano solo il '
          'buffer con la lettera', () {
        final effect = _effectOf(_withSetup(setup, manager.edgeAlgorithm));
        expect(effect.end, standard);
        expect(effect.edges, _edgeSwap(edgeBuffer, place));
        expect(effect.corners, _changes(_tPermCorners));
      });
    }
  });

  group('setup degli angoli', () {
    for (final letter in cornerLetters) {
      final setup = manager.cornerSetup(letter)!;
      final place = '${scheme.cornerWithLetter(letter, standard)}';

      test('$letter ($place): "$setup" porta lo sticker nel bersaglio', () {
        final sequence = setup.toMoveSequence();
        final state = CubeState.solved.applyAll(sequence.cubeMoves);
        final target = _cornerPlaceIn(method.cornerTarget, sequence.end);
        expect(
          state.cornerStickerAt(target),
          scheme.cornerWithLetter(letter, standard),
        );
      });

      test('$letter ($place): setup, Y-perm ridotta e annullamento scambiano '
          'solo il buffer con la lettera', () {
        final effect = _effectOf(_withSetup(setup, manager.cornerAlgorithm));
        expect(effect.end, standard);
        expect(effect.corners, _cornerSwap(cornerBuffer, place));
        expect(effect.edges, _changes(_yPermEdges));
      });
    }
  });

  group('algoritmi', () {
    test('la T-perm scambia gli spigoli UR e UL e gli angoli URF e UBR', () {
      final effect = _effectOf(manager.edgeAlgorithm);
      expect(effect.end, standard);
      expect(effect.edges, _changes(_tPermEdges));
      expect(effect.corners, _changes(_tPermCorners));
    });

    test('la Y-perm ridotta scambia LBU con DFR e gli spigoli UB e UL', () {
      final effect = _effectOf(manager.cornerAlgorithm);
      expect(effect.end, standard);
      expect(effect.corners, _changes(_yPermCorners));
      expect(effect.edges, _changes(_yPermEdges));
    });

    test('la parità scambia le due coppie lasciate da T-perm e Y-perm', () {
      // Gli angoli sono quelli che scambia la T-perm, gli spigoli quelli che
      // scambia la Y-perm ridotta. Gli algoritmi sono tre: le due Ra-perm
      // predefinite e quello di Federico.
      expect(manager.parityAlgorithms, hasLength(3));
      for (final algorithm in manager.parityAlgorithms) {
        final effect = _effectOf(algorithm);
        expect(effect.end, standard, reason: '$algorithm');
        expect(effect.corners, _changes(_tPermCorners), reason: '$algorithm');
        expect(effect.edges, _changes(_yPermEdges), reason: '$algorithm');
      }
    });

    test('le scorciatoie J scambiano il buffer con lo spigolo e basta', () {
      // Fanno sugli angoli lo stesso effetto fisso della T-perm.
      for (final letter in ['A', 'C']) {
        final place = '${scheme.edgeWithLetter(letter, standard)}';
        expect(manager.edgeShortcuts(letter), isNotEmpty, reason: letter);
        for (final algorithm in manager.edgeShortcuts(letter)) {
          final effect = _effectOf(algorithm);
          final reason = '$letter: $algorithm';
          expect(effect.end, standard, reason: reason);
          expect(effect.edges, _edgeSwap(edgeBuffer, place), reason: reason);
          expect(effect.corners, _changes(_tPermCorners), reason: reason);
        }
      }
    });
  });
}
