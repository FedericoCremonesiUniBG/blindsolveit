import 'package:flutter_test/flutter_test.dart';

import 'package:blindsolveit/entities/letter_scheme.dart';
import 'package:blindsolveit/entities/method.dart';
import 'package:blindsolveit/entities/orientation.dart';

import '../fixtures/sticker_text.dart';

void main() {
  group('Method.oldPochmann', () {
    final method = Method.oldPochmann;

    test('il nome è Old Pochmann', () {
      expect(method.name, 'Old Pochmann');
    });

    test('il buffer degli spigoli è lo sticker U di UR', () {
      expect(method.edgeBuffer, edgeSticker('UR'));
    });

    test('il bersaglio degli spigoli è lo sticker U di UL', () {
      expect(method.edgeTarget, edgeSticker('UL'));
    });

    test('il buffer degli angoli è lo sticker L di LBU', () {
      expect(method.cornerBuffer, cornerSticker('LBU'));
    });

    test('il bersaglio degli angoli è lo sticker D di DFR', () {
      expect(method.cornerTarget, cornerSticker('DFR'));
    });

    test('con lo schema Speffz le lettere sono B, D, E e V', () {
      const standard = Orientation.standard;
      final scheme = LetterScheme.speffz;
      expect(scheme.letterOfEdge(method.edgeBuffer, standard), 'B');
      expect(scheme.letterOfEdge(method.edgeTarget, standard), 'D');
      expect(scheme.letterOfCorner(method.cornerBuffer, standard), 'E');
      expect(scheme.letterOfCorner(method.cornerTarget, standard), 'V');
    });

    test('è sempre lo stesso oggetto', () {
      expect(identical(Method.oldPochmann, Method.oldPochmann), isTrue);
    });
  });

  group('Method', () {
    test('si può creare un metodo con altri buffer e bersagli', () {
      final method = Method(
        name: 'Prova',
        edgeBuffer: edgeSticker('UF'),
        edgeTarget: edgeSticker('UB'),
        cornerBuffer: cornerSticker('URF'),
        cornerTarget: cornerSticker('UBR'),
      );
      expect(method.name, 'Prova');
      expect(method.edgeBuffer, edgeSticker('UF'));
      expect(method.edgeTarget, edgeSticker('UB'));
      expect(method.cornerBuffer, cornerSticker('URF'));
      expect(method.cornerTarget, cornerSticker('UBR'));
    });
  });
}
