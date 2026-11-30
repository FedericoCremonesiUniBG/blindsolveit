import 'dart:math';
import 'dart:typed_data';

import 'package:blindsolveit/entities/kociemba_facelets.dart';
import 'package:blindsolveit/frameworks_drivers/gan_driver/gan_cube_events.dart';
import 'package:blindsolveit/frameworks_drivers/gan_driver/gan_message_view.dart';

const _moveMessage = 0x01;
const _faceletsMessage = 0xED;
const _batteryMessage = 0xEF;
const _historyMessage = 0xD1;

/// Ogni blocco di mossa occupa 72 bit (9 byte).
const _moveChunkBits = 72;

/// Codice a 6 bit della faccia, nell'ordine U, R, F, D, L, B.
const _moveFaceCodes = [2, 32, 8, 1, 16, 4];

/// Nella cronologia le mosse partono dal bit 24 e occupano 4 bit ciascuna.
const _historyFirstBit = 24;
const _historyMoveBits = 4;

/// Codice a 3 bit della faccia nella cronologia, nell'ordine U, R, F, D, L, B.
const _historyFaceCodes = [1, 5, 3, 0, 4, 2];

/// Decodifica un messaggio Gen4 già decifrato negli eventi che contiene.
///
/// Restituisce una lista vuota per i messaggi non gestiti (giroscopio,
/// informazioni hardware e altri). Traduzione di `handleStateEvent` di
/// gan-web-bluetooth e smartcube-web-bluetooth (Pau Oliva e Andy Fedotov,
/// licenza MIT), senza la gestione dei numeri di serie e delle mosse perse,
/// che richiede uno stato e si fa nel connettore. La cronologia delle mosse
/// (`0xD1`) si legge qui; il formato è stato verificato con un GAN i4
/// (card #35).
List<GanCubeEvent> parseGanGen4Message(Uint8List message) {
  final view = GanMessageView(message);
  final eventType = view.getBitWord(0, 8);
  return switch (eventType) {
    _moveMessage => _parseMoves(view, message.length),
    _faceletsMessage => <GanCubeEvent>[_parseFacelets(view)],
    _batteryMessage => <GanCubeEvent>[_parseBattery(view)],
    _historyMessage => <GanCubeEvent>[_parseHistory(view, message.length)],
    _ => const <GanCubeEvent>[],
  };
}

/// Un messaggio può contenere più blocchi di mossa, uno dopo l'altro.
List<GanCubeEvent> _parseMoves(GanMessageView view, int messageLength) {
  final events = <GanCubeEvent>[];
  var offset = 0;
  while (offset + _moveChunkBits <= messageLength * 8 &&
      view.getBitWord(offset, 8) == _moveMessage) {
    final cubeTimestamp = view.getBitWord(offset + 16, 32, littleEndian: true);
    final serial = view.getBitWord(offset + 48, 16, littleEndian: true);
    final direction = view.getBitWord(offset + 64, 2);
    final face = _moveFaceCodes.indexOf(view.getBitWord(offset + 66, 6));
    if (face < 0) break;
    events.add(
      GanMoveEvent(
        serial: serial,
        face: face,
        direction: direction,
        cubeTimestamp: cubeTimestamp,
      ),
    );
    offset += _moveChunkBits;
  }
  return events;
}

GanFaceletsEvent _parseFacelets(GanMessageView view) {
  final serial = view.getBitWord(16, 16, littleEndian: true);

  final cp = <int>[];
  final co = <int>[];
  for (var i = 0; i < 7; i++) {
    cp.add(view.getBitWord(32 + i * 3, 3));
    co.add(view.getBitWord(53 + i * 2, 2));
  }
  // L'ultimo angolo non viene trasmesso: la somma delle posizioni è 28 e
  // quella degli orientamenti è un multiplo di 3.
  cp.add(28 - _sum(cp));
  co.add((3 - _sum(co) % 3) % 3);

  final ep = <int>[];
  final eo = <int>[];
  for (var i = 0; i < 11; i++) {
    ep.add(view.getBitWord(69 + i * 4, 4));
    eo.add(view.getBitWord(113 + i, 1));
  }
  // Anche l'ultimo spigolo si ricava: la somma delle posizioni è 66 e quella
  // degli orientamenti è pari.
  ep.add(66 - _sum(ep));
  eo.add((2 - _sum(eo) % 2) % 2);

  return GanFaceletsEvent(
    serial: serial,
    cp: cp,
    co: co,
    ep: ep,
    eo: eo,
    facelets: kociembaFacelets(cp: cp, co: co, ep: ep, eo: eo),
  );
}

/// La risposta alla richiesta della cronologia: dopo il numero di serie della
/// mossa più recente seguono le mosse, una ogni 4 bit, dalla più recente alla
/// più vecchia. Il codice 7 e gli altri codici di faccia non validi indicano
/// un posto senza mossa e si saltano.
GanMoveHistoryEvent _parseHistory(GanMessageView view, int messageLength) {
  final dataLength = view.getBitWord(8, 8);
  final newestSerial = view.getBitWord(16, 8);
  final moves = <GanHistoryMove>[];
  for (var i = 0; i < (dataLength - 1) * 2; i++) {
    final bit = _historyFirstBit + i * _historyMoveBits;
    if (bit + _historyMoveBits > messageLength * 8) {
      break;
    }
    final face = _historyFaceCodes.indexOf(view.getBitWord(bit, 3));
    if (face < 0) {
      continue;
    }
    moves.add(
      GanHistoryMove(
        serial: (newestSerial - i) & 0xFF,
        face: face,
        direction: view.getBitWord(bit + 3, 1),
      ),
    );
  }
  return GanMoveHistoryEvent(moves: moves);
}

GanBatteryEvent _parseBattery(GanMessageView view) {
  final dataLength = view.getBitWord(8, 8);
  final level = view.getBitWord(8 + dataLength * 8, 8);
  return GanBatteryEvent(level: min(level, 100));
}

int _sum(List<int> values) => values.fold(0, (total, value) => total + value);
