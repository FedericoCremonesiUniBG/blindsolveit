import 'package:flutter_test/flutter_test.dart';

import 'package:blindsolveit/use_cases/connection_status.dart';
import 'package:blindsolveit/use_cases/interfaces/i_cube_connection.dart';

FoundCube _cube(String id, String name) => FoundCube(id: id, name: name);

CubeConnectionException _error(String message) =>
    CubeConnectionException(message);

void main() {
  group('Disconnected', () {
    test('è diverso da ogni altro stato della connessione', () {
      const disconnected = Disconnected();
      final connecting = Connecting(_cube('a', 'GANi4_prova'));

      expect(disconnected, isNot(connecting));
      expect(connecting, isNot(disconnected));
    });
  });

  group('Connecting e Connected', () {
    test('con lo stesso cubo sono uguali a se stessi', () {
      final connecting = Connecting(_cube('a', 'GANi4_prova'));
      final sameConnecting = Connecting(_cube('a', 'GANi4_prova'));
      final connected = Connected(_cube('a', 'GANi4_prova'));
      final sameConnected = Connected(_cube('a', 'GANi4_prova'));

      expect(connecting, sameConnecting);
      expect(connecting.hashCode, sameConnecting.hashCode);
      expect(connected, sameConnected);
      expect(connected.hashCode, sameConnected.hashCode);
    });

    test('con cubi diversi sono diversi', () {
      expect(
        Connecting(_cube('a', 'GANi4_prova')),
        isNot(Connecting(_cube('b', 'GANi4_prova'))),
      );
      expect(
        Connected(_cube('a', 'GANi4_prova')),
        isNot(Connected(_cube('a', 'GANi4_altro'))),
      );
    });

    test('di tipo diverso non sono uguali, anche con lo stesso cubo', () {
      expect(
        Connecting(_cube('a', 'GANi4_prova')),
        isNot(Connected(_cube('a', 'GANi4_prova'))),
      );
    });
  });

  group('ConnectionFailed', () {
    test('è uguale solo con lo stesso cubo e lo stesso errore', () {
      final error = _error('cubo occupato');
      final failed = ConnectionFailed(_cube('a', 'GANi4_prova'), error);

      expect(failed, ConnectionFailed(_cube('a', 'GANi4_prova'), error));
      expect(
        failed.hashCode,
        ConnectionFailed(_cube('a', 'GANi4_prova'), error).hashCode,
      );
      expect(failed, isNot(ConnectionFailed(_cube('b', 'GANi4_prova'), error)));
      expect(
        failed,
        isNot(ConnectionFailed(_cube('a', 'GANi4_prova'), _error('altro'))),
      );
    });

    test("si scrive con il nome del cubo e senza l'identificativo", () {
      final failed = ConnectionFailed(
        _cube('device-id', 'GANi4_prova'),
        _error('cubo occupato'),
      );

      expect(failed.toString(), contains('GANi4_prova'));
      expect(failed.toString(), contains('cubo occupato'));
      expect(failed.toString(), isNot(contains('device-id')));
    });
  });
}
