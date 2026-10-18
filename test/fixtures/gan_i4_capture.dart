import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

/// Mossa registrata e decodificata dalla libreria originale.
class CapturedMove {
  CapturedMove({
    required this.move,
    required this.face,
    required this.direction,
    required this.cubeTimestamp,
    required this.localTimestamp,
  });

  /// Notazione della mossa, per esempio "R" o "U'".
  final String move;

  /// Faccia nell'ordine del protocollo GAN: 0 U, 1 R, 2 F, 3 D, 4 L, 5 B.
  final int face;

  /// Verso: 0 orario, 1 antiorario.
  final int direction;

  /// Istante della mossa secondo l'orologio interno del cubo, in millisecondi.
  final int cubeTimestamp;

  /// Istante di arrivo della mossa secondo l'orologio del dispositivo che ha
  /// fatto la registrazione, in millisecondi.
  final int localTimestamp;
}

/// Sessione registrata con un GAN i4 (protocollo Gen4), tratta da
/// smartcube-web-bluetooth (licenza MIT, vedi fixtures/gan_i4/README.md).
/// Contiene i pacchetti cifrati ricevuti dal cubo e le mosse che la libreria
/// originale ne ha ricavato: sono l'ingresso e il risultato atteso dei test
/// della traduzione del driver.
/// Sessione registrata con un GAN i4 (protocollo Gen4), tratta da
/// smartcube-web-bluetooth (licenza MIT, vedi fixtures/gan_i4/README.md).
/// Contiene i pacchetti cifrati ricevuti dal cubo e gli eventi che la libreria
/// originale ne ha ricavato: sono l'ingresso e il risultato atteso dei test
/// della traduzione del driver.
class GanI4Capture {
  GanI4Capture._(
    this.mac,
    this.notifications,
    this.moves,
    this.facelets,
    this.batteryLevel,
  );

  /// MAC del cubo registrato, da cui si ricava la chiave di cifratura.
  final String mac;

  /// Pacchetti cifrati ricevuti dal cubo, nell'ordine di arrivo.
  final List<Uint8List> notifications;

  /// Mosse decodificate dalla libreria originale, nell'ordine di arrivo.
  final List<CapturedMove> moves;

  /// Stati del cubo decodificati dalla libreria originale (stringhe di 54
  /// caratteri nella notazione di Kociemba), nell'ordine di arrivo.
  final List<String> facelets;

  /// Livello di batteria decodificato dalla libreria originale, in percentuale.
  final int batteryLevel;

  static GanI4Capture load() {
    final file = File('test/fixtures/gan_i4/gan_i4_capture.json');
    final json = jsonDecode(file.readAsStringSync()) as Map<String, dynamic>;

    final notifications = <Uint8List>[];
    for (final entry in json['traffic'] as List<dynamic>) {
      final traffic = entry as Map<String, dynamic>;
      if (traffic['op'] == 'notify') {
        notifications.add(hexToBytes(traffic['data'] as String));
      }
    }

    final moves = <CapturedMove>[];
    final facelets = <String>[];
    int? batteryLevel;
    for (final entry in json['events'] as List<dynamic>) {
      final event =
          (entry as Map<String, dynamic>)['event'] as Map<String, dynamic>;
      if (event['type'] == 'MOVE') {
        moves.add(
          CapturedMove(
            move: event['move'] as String,
            face: event['face'] as int,
            direction: event['direction'] as int,
            cubeTimestamp: event['cubeTimestamp'] as int,
            localTimestamp: event['localTimestamp'] as int,
          ),
        );
      } else if (event['type'] == 'FACELETS') {
        facelets.add(event['facelets'] as String);
      } else if (event['type'] == 'BATTERY') {
        batteryLevel = event['batteryLevel'] as int;
      }
    }

    final device = json['device'] as Map<String, dynamic>;
    return GanI4Capture._(
      device['mac'] as String,
      notifications,
      moves,
      facelets,
      batteryLevel!,
    );
  }
}

/// Converte un testo esadecimale (due caratteri per byte) in byte.
Uint8List hexToBytes(String hex) {
  final bytes = Uint8List(hex.length ~/ 2);
  for (var i = 0; i < bytes.length; i++) {
    bytes[i] = int.parse(hex.substring(2 * i, 2 * i + 2), radix: 16);
  }
  return bytes;
}
