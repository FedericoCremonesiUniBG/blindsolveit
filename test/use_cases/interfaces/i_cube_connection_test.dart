import 'package:flutter_test/flutter_test.dart';

import 'package:blindsolveit/use_cases/interfaces/i_cube_connection.dart';

FoundCube _cube(String id, String name) => FoundCube(id: id, name: name);

void main() {
  group('FoundCube', () {
    test('due cubi con lo stesso identificativo e nome sono uguali', () {
      expect(_cube('a', 'GANi4_prova'), _cube('a', 'GANi4_prova'));
      expect(
        _cube('a', 'GANi4_prova').hashCode,
        _cube('a', 'GANi4_prova').hashCode,
      );
    });

    test('cubi con identificativo o nome diversi sono diversi', () {
      expect(_cube('a', 'GANi4_prova'), isNot(_cube('b', 'GANi4_prova')));
      expect(_cube('a', 'GANi4_prova'), isNot(_cube('a', 'GANi4_altro')));
    });

    test("si scrive con il nome e senza l'identificativo", () {
      final text = _cube('device-id', 'GANi4_prova').toString();

      expect(text, contains('GANi4_prova'));
      expect(text, isNot(contains('device-id')));
    });
  });

  group('CubeConnectionException', () {
    test('si scrive con il suo messaggio', () {
      const error = CubeConnectionException('cubo non raggiungibile');

      expect(error.toString(), contains('cubo non raggiungibile'));
    });
  });
}
