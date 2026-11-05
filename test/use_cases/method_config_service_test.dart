import 'package:flutter_test/flutter_test.dart';

import 'package:blindsolveit/entities/letter_scheme.dart';
import 'package:blindsolveit/entities/method.dart';
import 'package:blindsolveit/use_cases/method_config_service.dart';

import '../fixtures/sticker_text.dart';

void main() {
  group('MethodConfigService', () {
    test('di default il metodo è Old Pochmann', () {
      expect(MethodConfigService().method, same(Method.oldPochmann));
    });

    test('di default lo schema di lettere è Speffz', () {
      expect(MethodConfigService().scheme, same(LetterScheme.speffz));
    });

    test('il metodo e lo schema non cambiano da una lettura all\'altra', () {
      final service = MethodConfigService();
      expect(service.method, same(service.method));
      expect(service.scheme, same(service.scheme));
    });

    test('si può dare un altro metodo', () {
      final other = Method(
        name: 'Prova',
        edgeBuffer: edgeSticker('UF'),
        edgeTarget: edgeSticker('UB'),
        cornerBuffer: cornerSticker('URF'),
        cornerTarget: cornerSticker('UBR'),
      );
      final service = MethodConfigService(method: other);
      expect(service.method, same(other));
      expect(service.scheme, same(LetterScheme.speffz));
    });
  });
}
