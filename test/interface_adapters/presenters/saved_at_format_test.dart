import 'package:flutter_test/flutter_test.dart';

import 'package:blindsolveit/interface_adapters/presenters/saved_at_format.dart';

void main() {
  group('formatSavedAt', () {
    test('scrive giorno, mese, anno, ora e minuti con gli zeri davanti', () {
      expect(formatSavedAt(DateTime(2026, 11, 7, 9, 5)), '07/11/2026 09:05');
    });

    test('con le due cifre piene non aggiunge zeri', () {
      expect(formatSavedAt(DateTime(2026, 12, 31, 23, 59)), '31/12/2026 23:59');
    });

    test('a mezzanotte scrive 00:00', () {
      expect(formatSavedAt(DateTime(2027, 1, 1)), '01/01/2027 00:00');
    });

    test("un istante in UTC si scrive nell'ora locale", () {
      final utc = DateTime.utc(2026, 11, 17, 20, 16);

      expect(formatSavedAt(utc), formatSavedAt(utc.toLocal()));
    });

    test('lo stesso istante in UTC e in ora locale dà lo stesso testo', () {
      final local = DateTime(2026, 3, 8, 14, 30);

      expect(formatSavedAt(local.toUtc()), formatSavedAt(local));
    });
  });
}
