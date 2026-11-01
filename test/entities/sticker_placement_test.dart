import 'dart:math';

import 'package:flutter_test/flutter_test.dart';

import 'package:blindsolveit/entities/cube_state.dart';
import 'package:blindsolveit/entities/move.dart';
import 'package:blindsolveit/entities/sticker.dart';
import 'package:blindsolveit/entities/sticker_placement.dart';

import '../fixtures/entity_shortcuts.dart';
import '../fixtures/move_text.dart';
import '../fixtures/sticker_text.dart';

// Gli sticker che cambiano posto dopo una sequenza sono scritti come
// "posto=sticker": al posto indicato c'è lo sticker che nel cubo risolto sta
// nel posto scritto a destra. Vengono da un modello indipendente in Python:
// gli sticker di un cubo fisico in 3D, con i centri, le mosse come rotazioni
// vere dello strato, e i nomi dati con il senso orario del prodotto misto
// delle normali. Nessuna tabella di Kociemba entra nel calcolo degli
// spostamenti. Lo stesso modello dà le stesse risposte delle formule del
// codice su 3000 sequenze casuali.

/// Dopo R: i 12 sticker di angolo dello strato destro cambiano posto.
const _cornersAfterR =
    'URF=FRD RFU=RDF FUR=DFR UBR=FUR BRU=URF RUB=RFU '
    'DFR=BDR FRD=DRB RDF=RBD DRB=BRU RBD=RUB BDR=UBR';

/// Dopo R: gli 8 sticker di spigolo dello strato destro cambiano posto.
const _edgesAfterR = 'UR=FR RU=RF DR=BR RD=RB FR=DR RF=RD BR=UR RB=RU';

/// Dopo F: i 12 sticker di angolo dello strato davanti cambiano posto.
const _cornersAfterF =
    'URF=LUF RFU=UFL FUR=FLU UFL=LFD FLU=FDL LUF=DLF '
    'DFR=RFU FRD=FUR RDF=URF DLF=RDF LFD=DFR FDL=FRD';

/// Dopo F: gli 8 sticker di spigolo dello strato davanti cambiano posto. Gli
/// sticker sulla faccia F restano sulla faccia F (FU=FL), gli altri passano
/// da una faccia all'altra (UF=LF).
const _edgesAfterF = 'UF=LF FU=FL DF=RF FD=FR FR=FU RF=UF FL=FD LF=DF';

/// Dopo la T-perm: due angoli (URF e UBR) si scambiano senza girarsi.
const _cornersAfterTPerm = 'URF=UBR RFU=BRU FUR=RUB UBR=URF BRU=RFU RUB=FUR';

/// Dopo la T-perm: due spigoli (UR e UL) si scambiano senza capovolgersi.
const _edgesAfterTPerm = 'UR=UL RU=LU UL=UR LU=RU';

/// Dopo lo scramble di prova: tutti i 24 sticker di angolo cambiano posto.
const _cornersAfterScramble =
    'URF=DLF RFU=LFD FUR=FDL UFL=BDR FLU=DRB LUF=RBD '
    'ULB=LBU LBU=BUL BUL=ULB UBR=LUF BRU=UFL RUB=FLU '
    'DFR=UBR FRD=BRU RDF=RUB DLF=DFR LFD=FRD FDL=RDF '
    'DBL=URF BLD=RFU LDB=FUR DRB=BLD RBD=LDB BDR=DBL';

/// Dopo lo scramble di prova: tutti i 24 sticker di spigolo cambiano posto.
const _edgesAfterScramble =
    'UR=LF RU=FL UF=RF FU=FR UL=UB LU=BU UB=DF BU=FD DR=UR RD=RU DF=UF FD=FU '
    'DL=RD LD=DR DB=RB BD=BR FR=LB RF=BL FL=DB LF=BD BL=LU LB=UL BR=DL RB=LD';

/// Legge gli sticker cambiati scritti come "posto=sticker", separati da
/// spazi. Il testo vuoto dà nessun cambiamento.
Map<String, String> _changes(String text) {
  final changes = <String, String>{};
  if (text.isEmpty) {
    return changes;
  }
  for (final pair in text.split(' ')) {
    final [place, sticker] = pair.split('=');
    changes[place] = sticker;
  }
  return changes;
}

/// Lo sticker di ogni posto, per tutti i [places]: quello indicato in
/// [changes], oppure lo sticker che nel cubo risolto ha il nome del posto.
Map<String, String> _complete(
  List<String> places,
  Map<String, String> changes,
) {
  return {for (final place in places) place: changes[place] ?? place};
}

/// Da "posto: sticker" a "sticker: posto".
Map<String, String> _inverse(Map<String, String> stickerAt) {
  return {for (final entry in stickerAt.entries) entry.value: entry.key};
}

/// Per ognuno dei 24 posti di angolo, lo sticker che ci si trova.
Map<String, String> _cornersAt(CubeState state) => {
  for (final name in cornerStickerNames)
    name: '${state.cornerStickerAt(cornerSticker(name))}',
};

/// Per ognuno dei 24 posti di spigolo, lo sticker che ci si trova.
Map<String, String> _edgesAt(CubeState state) => {
  for (final name in edgeStickerNames)
    name: '${state.edgeStickerAt(edgeSticker(name))}',
};

/// Per ognuno dei 24 sticker di angolo, il posto in cui si trova.
Map<String, String> _cornersPlaced(CubeState state) => {
  for (final name in cornerStickerNames)
    name: '${state.cornerPlaceOf(cornerSticker(name))}',
};

/// Per ognuno dei 24 sticker di spigolo, il posto in cui si trova.
Map<String, String> _edgesPlaced(CubeState state) => {
  for (final name in edgeStickerNames)
    name: '${state.edgePlaceOf(edgeSticker(name))}',
};

/// Controlla tutti i 48 posti e tutti i 48 sticker: cambiano solo quelli
/// indicati in [corners] e [edges] (scritti come in [_changes]), e dove si
/// trova ogni sticker è il contrario di quale sticker sta in ogni posto.
void _expectChanges(CubeState state, {String corners = '', String edges = ''}) {
  final cornerMap = _complete(cornerStickerNames, _changes(corners));
  final edgeMap = _complete(edgeStickerNames, _changes(edges));

  expect(_cornersAt(state), cornerMap);
  expect(_edgesAt(state), edgeMap);
  expect(_cornersPlaced(state), _inverse(cornerMap));
  expect(_edgesPlaced(state), _inverse(edgeMap));
}

/// Uno stato raggiunto con tra 0 e 30 mosse di faccia a caso.
CubeState _randomState(Random random) {
  final count = random.nextInt(31);
  final moves = [
    for (var i = 0; i < count; i++)
      Move(
        Face.values[random.nextInt(Face.values.length)],
        Turn.values[random.nextInt(Turn.values.length)],
      ),
  ];
  return CubeState.solved.applyAll(moves);
}

void main() {
  group('StickerPlacement: cubo risolto', () {
    test('ogni posto ha lo sticker che porta il suo nome', () {
      _expectChanges(CubeState.solved);
    });
  });

  group('StickerPlacement: una mossa', () {
    test('R sposta gli sticker dello strato destro', () {
      _expectChanges(
        CubeState.solved.applyAll(readMoves('R')),
        corners: _cornersAfterR,
        edges: _edgesAfterR,
      );
    });

    test('F sposta gli sticker dello strato davanti', () {
      _expectChanges(
        CubeState.solved.applyAll(readMoves('F')),
        corners: _cornersAfterF,
        edges: _edgesAfterF,
      );
    });
  });

  group('StickerPlacement: sequenze', () {
    test('la T-perm scambia gli spigoli UR e UL e gli angoli URF e UBR', () {
      _expectChanges(
        CubeState.solved.applyAll(readMoves(tPermNotation)),
        corners: _cornersAfterTPerm,
        edges: _edgesAfterTPerm,
      );
    });

    test('lo scramble di prova sposta tutti gli sticker', () {
      _expectChanges(
        CubeState.solved.applyAll(readMoves(scrambleNotation)),
        corners: _cornersAfterScramble,
        edges: _edgesAfterScramble,
      );
    });
  });

  group('StickerPlacement: stati costruiti a mano', () {
    // Qui il legame dipende solo dalle quattro liste dello stato, non dalle
    // mosse: bastano per provare permutazione e orientamento una alla volta.
    const noCornerTwist = [0, 0, 0, 0, 0, 0, 0, 0];
    const noEdgeFlip = [0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0];
    const cornersInPlace = [0, 1, 2, 3, 4, 5, 6, 7];
    const edgesInPlace = [0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11];

    test('un angolo girato porta ogni sticker al posto seguente', () {
      // L'angolo URF girato di un terzo di giro e UFL di due terzi (la somma
      // degli orientamenti deve essere un multiplo di 3). Con l'orientamento
      // 1 lo sticker U di URF sta dove si legge RFU, e così via in senso
      // orario.
      final state = stateFromPieces(
        cornersInPlace,
        [1, 2, 0, 0, 0, 0, 0, 0],
        edgesInPlace,
        noEdgeFlip,
      );

      _expectChanges(
        state,
        corners: 'URF=FUR RFU=URF FUR=RFU UFL=FLU FLU=LUF LUF=UFL',
      );
    });

    test('uno spigolo capovolto scambia i suoi due sticker', () {
      final state = stateFromPieces(
        cornersInPlace,
        noCornerTwist,
        edgesInPlace,
        [1, 1, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0],
      );

      _expectChanges(state, edges: 'UR=RU RU=UR UF=FU FU=UF');
    });

    test('due angoli scambiati si scambiano gli sticker', () {
      // Nessuna sequenza di mosse dà questo stato (la parità delle
      // permutazioni non torna), ma il legame lo descrive lo stesso.
      final state = stateFromPieces(
        [1, 0, 2, 3, 4, 5, 6, 7],
        noCornerTwist,
        edgesInPlace,
        noEdgeFlip,
      );

      _expectChanges(
        state,
        corners: 'URF=UFL RFU=FLU FUR=LUF UFL=URF FLU=RFU LUF=FUR',
      );
    });
  });

  group('StickerPlacement: sequenze casuali', () {
    test('sticker di un posto e posto di uno sticker si invertono', () {
      final random = Random(38);

      for (var n = 0; n < 200; n++) {
        final state = _randomState(random);

        for (final name in cornerStickerNames) {
          final sticker = cornerSticker(name);

          expect(
            state.cornerPlaceOf(state.cornerStickerAt(sticker)),
            sticker,
            reason: 'angolo $name, sequenza $n',
          );
          expect(
            state.cornerStickerAt(state.cornerPlaceOf(sticker)),
            sticker,
            reason: 'angolo $name, sequenza $n',
          );
        }
        for (final name in edgeStickerNames) {
          final sticker = edgeSticker(name);

          expect(
            state.edgePlaceOf(state.edgeStickerAt(sticker)),
            sticker,
            reason: 'spigolo $name, sequenza $n',
          );
          expect(
            state.edgeStickerAt(state.edgePlaceOf(sticker)),
            sticker,
            reason: 'spigolo $name, sequenza $n',
          );
        }
      }
    });

    test('gli sticker di un posto vengono dallo stesso pezzo, in ordine', () {
      final random = Random(38);

      for (var n = 0; n < 200; n++) {
        final state = _randomState(random);

        for (var index = 0; index < 8; index++) {
          // Il primo sticker del posto e i due che lo seguono in senso
          // orario devono essere i tre sticker di un solo angolo, nello
          // stesso ordine.
          final first = state.cornerStickerAt(CornerSticker.at(index, 0));
          for (var slot = 1; slot < 3; slot++) {
            expect(
              state.cornerStickerAt(CornerSticker.at(index, slot)),
              CornerSticker.at(first.cornerIndex, (first.slot + slot) % 3),
              reason: 'angolo $index, posto $slot, sequenza $n',
            );
          }
        }
        for (var index = 0; index < 12; index++) {
          final first = state.edgeStickerAt(EdgeSticker.at(index, 0));
          expect(
            state.edgeStickerAt(EdgeSticker.at(index, 1)),
            EdgeSticker.at(first.edgeIndex, (first.slot + 1) % 2),
            reason: 'spigolo $index, sequenza $n',
          );
        }
      }
    });
  });
}
