import 'package:flutter_test/flutter_test.dart';

import 'package:blindsolveit/entities/move.dart';
import 'package:blindsolveit/entities/sticker.dart';

import '../fixtures/sticker_text.dart';

/// I 24 sticker di angolo: gli otto angoli nell'ordine di Kociemba (URF, UFL,
/// ULB, UBR, DFR, DLF, DBL, DRB), ciascuno con i suoi tre sticker nell'ordine
/// in cui si legge la terna di facce. Vengono da un modello indipendente in
/// Python: gli sticker di un cubo fisico in 3D, con il senso orario deciso dal
/// prodotto misto delle normali delle facce.
final _cornerStickers =
    ('URF RFU FUR UFL FLU LUF ULB LBU BUL UBR BRU RUB '
            'DFR FRD RDF DLF LFD FDL DBL BLD LDB DRB RBD BDR')
        .split(' ');

/// I 24 sticker di spigolo: i dodici spigoli nell'ordine di Kociemba (UR, UF,
/// UL, UB, DR, DF, DL, DB, FR, FL, BL, BR), ciascuno con i suoi due sticker.
final _edgeStickers =
    ('UR RU UF FU UL LU UB BU DR RD DF FD '
            'DL LD DB BD FR RF FL LF BL LB BR RB')
        .split(' ');

/// Il cambio di nomi di una rotazione z2: U e D si scambiano, R e L si
/// scambiano, F e B restano.
Face _z2(Face face) => switch (face) {
  Face.up => Face.down,
  Face.down => Face.up,
  Face.right => Face.left,
  Face.left => Face.right,
  Face.front || Face.back => face,
};

/// Lo scambio delle sole U e D: una riflessione, non una rotazione.
Face _swapUpAndDown(Face face) => switch (face) {
  Face.up => Face.down,
  Face.down => Face.up,
  _ => face,
};

/// Vero se le tre facce, in questo ordine, sono uno sticker di angolo.
bool _isCornerSticker(Face a, Face b, Face c) {
  try {
    CornerSticker(a, b, c);
    return true;
  } on ArgumentError {
    return false;
  }
}

/// Vero se le due facce, in questo ordine, sono uno sticker di spigolo.
bool _isEdgeSticker(Face a, Face b) {
  try {
    EdgeSticker(a, b);
    return true;
  } on ArgumentError {
    return false;
  }
}

void main() {
  group('CornerSticker', () {
    test('accetta solo le 24 terne di facce che sono sticker di angolo', () {
      final accepted = <String>{
        for (final a in Face.values)
          for (final b in Face.values)
            for (final c in Face.values)
              if (_isCornerSticker(a, b, c))
                '${a.letter}${b.letter}${c.letter}',
      };

      expect(accepted, hasLength(24));
      expect(accepted, _cornerStickers.toSet());
    });

    test('rifiuta le terne che non sono sticker di angolo', () {
      final invalid = <(Face, Face, Face)>[
        // Le facce di URF in senso antiorario.
        (Face.up, Face.front, Face.right),
        // Una faccia ripetuta.
        (Face.up, Face.up, Face.front),
        (Face.right, Face.right, Face.right),
        // Due facce opposte.
        (Face.up, Face.down, Face.front),
        (Face.front, Face.right, Face.back),
      ];

      for (final (a, b, c) in invalid) {
        expect(
          () => CornerSticker(a, b, c),
          throwsArgumentError,
          reason: '${a.letter}${b.letter}${c.letter}',
        );
      }
    });

    test('uguaglianza e testo', () {
      expect(cornerSticker('ULB'), cornerSticker('ULB'));
      expect(cornerSticker('ULB').hashCode, cornerSticker('ULB').hashCode);
      // LBU è un altro sticker dello stesso angolo.
      expect(cornerSticker('ULB'), isNot(cornerSticker('LBU')));
      expect(cornerSticker('ULB').toString(), 'ULB');
    });

    test('mapFaces cambia le tre facce una per una', () {
      expect(cornerSticker('ULB').mapFaces(_z2), cornerSticker('DRB'));
      expect(cornerSticker('FUR').mapFaces(_z2), cornerSticker('FDL'));
      expect(
        cornerSticker('ULB').mapFaces((face) => face),
        cornerSticker('ULB'),
      );
    });

    test('mapFaces rifiuta un cambio che non è una rotazione', () {
      expect(
        () => cornerSticker('URF').mapFaces(_swapUpAndDown),
        throwsArgumentError,
      );
    });
  });

  group('EdgeSticker', () {
    test('accetta solo le 24 coppie di facce che sono sticker di spigolo', () {
      final accepted = <String>{
        for (final a in Face.values)
          for (final b in Face.values)
            if (_isEdgeSticker(a, b)) '${a.letter}${b.letter}',
      };

      expect(accepted, hasLength(24));
      expect(accepted, _edgeStickers.toSet());
    });

    test('rifiuta le coppie che non sono sticker di spigolo', () {
      final invalid = <(Face, Face)>[
        // La stessa faccia due volte.
        (Face.up, Face.up),
        // Due facce opposte.
        (Face.up, Face.down),
        (Face.right, Face.left),
        (Face.front, Face.back),
      ];

      for (final (a, b) in invalid) {
        expect(
          () => EdgeSticker(a, b),
          throwsArgumentError,
          reason: '${a.letter}${b.letter}',
        );
      }
    });

    test('uguaglianza e testo', () {
      expect(edgeSticker('UF'), edgeSticker('UF'));
      expect(edgeSticker('UF').hashCode, edgeSticker('UF').hashCode);
      // FU è l'altro sticker dello stesso spigolo.
      expect(edgeSticker('UF'), isNot(edgeSticker('FU')));
      expect(edgeSticker('UF').toString(), 'UF');
    });

    test('mapFaces cambia le due facce una per una', () {
      expect(edgeSticker('UB').mapFaces(_z2), edgeSticker('DB'));
      expect(edgeSticker('LF').mapFaces(_z2), edgeSticker('RF'));
      expect(edgeSticker('UB').mapFaces((face) => face), edgeSticker('UB'));
    });
  });
}
