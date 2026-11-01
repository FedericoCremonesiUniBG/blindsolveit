import 'package:flutter_test/flutter_test.dart';

import 'package:blindsolveit/entities/move.dart';
import 'package:blindsolveit/entities/sticker.dart';

import '../fixtures/sticker_text.dart';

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
      expect(accepted, cornerStickerNames.toSet());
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

    test("numero dell'angolo e posto seguono l'ordine di Kociemba", () {
      // I 24 sticker sono scritti angolo per angolo, tre per volta.
      for (var k = 0; k < 24; k++) {
        final sticker = cornerSticker(cornerStickerNames[k]);

        expect(sticker.cornerIndex, k ~/ 3, reason: '$sticker');
        expect(sticker.slot, k % 3, reason: '$sticker');
      }
    });

    test('alcuni sticker, uno per uno', () {
      // (sticker, numero dell'angolo, posto tra i suoi tre)
      const cases = <(String, int, int)>[
        ('URF', 0, 0),
        ('RFU', 0, 1),
        ('FUR', 0, 2),
        ('ULB', 2, 0),
        ('DFR', 4, 0),
        ('LDB', 6, 2),
        ('DRB', 7, 0),
        ('BDR', 7, 2),
      ];

      for (final (text, index, slot) in cases) {
        final sticker = cornerSticker(text);

        expect(sticker.cornerIndex, index, reason: text);
        expect(sticker.slot, slot, reason: text);
      }
    });

    test("at è l'inverso di cornerIndex e slot", () {
      for (var index = 0; index < 8; index++) {
        for (var slot = 0; slot < 3; slot++) {
          final sticker = CornerSticker.at(index, slot);

          expect(sticker, cornerSticker(cornerStickerNames[index * 3 + slot]));
          expect(sticker.cornerIndex, index);
          expect(sticker.slot, slot);
        }
      }
    });

    test('at rifiuta numeri fuori misura', () {
      const invalid = <(int, int)>[(-1, 0), (8, 0), (0, -1), (0, 3)];

      for (final (index, slot) in invalid) {
        expect(
          () => CornerSticker.at(index, slot),
          throwsArgumentError,
          reason: 'angolo $index, posto $slot',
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
      expect(accepted, edgeStickerNames.toSet());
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

    test("numero dello spigolo e posto seguono l'ordine di Kociemba", () {
      // I 24 sticker sono scritti spigolo per spigolo, due per volta.
      for (var k = 0; k < 24; k++) {
        final sticker = edgeSticker(edgeStickerNames[k]);

        expect(sticker.edgeIndex, k ~/ 2, reason: '$sticker');
        expect(sticker.slot, k % 2, reason: '$sticker');
      }
    });

    test('alcuni sticker, uno per uno', () {
      // (sticker, numero dello spigolo, posto tra i suoi due)
      const cases = <(String, int, int)>[
        ('UR', 0, 0),
        ('RU', 0, 1),
        ('FU', 1, 1),
        ('DB', 7, 0),
        ('RF', 8, 1),
        ('LB', 10, 1),
        ('BR', 11, 0),
      ];

      for (final (text, index, slot) in cases) {
        final sticker = edgeSticker(text);

        expect(sticker.edgeIndex, index, reason: text);
        expect(sticker.slot, slot, reason: text);
      }
    });

    test("at è l'inverso di edgeIndex e slot", () {
      for (var index = 0; index < 12; index++) {
        for (var slot = 0; slot < 2; slot++) {
          final sticker = EdgeSticker.at(index, slot);

          expect(sticker, edgeSticker(edgeStickerNames[index * 2 + slot]));
          expect(sticker.edgeIndex, index);
          expect(sticker.slot, slot);
        }
      }
    });

    test('at rifiuta numeri fuori misura', () {
      const invalid = <(int, int)>[(-1, 0), (12, 0), (0, -1), (0, 2)];

      for (final (index, slot) in invalid) {
        expect(
          () => EdgeSticker.at(index, slot),
          throwsArgumentError,
          reason: 'spigolo $index, posto $slot',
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
