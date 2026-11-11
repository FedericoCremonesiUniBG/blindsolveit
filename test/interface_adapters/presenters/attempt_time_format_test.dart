import 'package:flutter_test/flutter_test.dart';

import 'package:blindsolveit/interface_adapters/presenters/attempt_time_format.dart';

void main() {
  group('formatAttemptTime', () {
    test('sotto il minuto dà i secondi e i millisecondi', () {
      expect(formatAttemptTime(const Duration(milliseconds: 3700)), '3.700');
    });

    test('zero si scrive 0.000', () {
      expect(formatAttemptTime(Duration.zero), '0.000');
    });

    test('da un minuto in su dà i minuti e i secondi a due cifre', () {
      const time = Duration(minutes: 1, seconds: 3, milliseconds: 5);

      expect(formatAttemptTime(time), '1:03.005');
    });

    test('oltre un ora i minuti continuano a contare', () {
      expect(formatAttemptTime(const Duration(minutes: 65)), '65:00.000');
    });

    test('i decimali si tagliano senza arrotondare', () {
      const time = Duration(milliseconds: 3799);

      expect(formatAttemptTime(time, decimals: 1), '3.7');
      expect(formatAttemptTime(time, decimals: 2), '3.79');
      expect(formatAttemptTime(time, decimals: 3), '3.799');
    });
  });
}
