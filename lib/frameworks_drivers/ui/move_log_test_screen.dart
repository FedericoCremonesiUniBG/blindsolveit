import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:universal_ble/universal_ble.dart';

import 'package:blindsolveit/frameworks_drivers/gan_driver/gan_commands.dart';
import 'package:blindsolveit/frameworks_drivers/gan_driver/gan_constants.dart';
import 'package:blindsolveit/frameworks_drivers/gan_driver/gan_cube_events.dart';
import 'package:blindsolveit/frameworks_drivers/gan_driver/gan_encrypter.dart';
import 'package:blindsolveit/frameworks_drivers/gan_driver/gan_gen4_parser.dart';
import 'package:blindsolveit/frameworks_drivers/ui/app_strings.dart';
import 'package:blindsolveit/frameworks_drivers/ui/move_log.dart';

/// Lo stato del cubo risolto, nella notazione di Kociemba (54 caratteri).
const _solvedFacelets =
    'UUUUUUUUURRRRRRRRRFFFFFFFFFDDDDDDDDDLLLLLLLLLBBBBBBBBB';

class MoveLogTestScreen extends StatefulWidget {
  const MoveLogTestScreen({required this.device, super.key});

  final BleDevice device;

  @override
  State<MoveLogTestScreen> createState() => _MoveLogTestScreenState();
}

class _MoveLogTestScreenState extends State<MoveLogTestScreen> {
  final MoveLog _log = MoveLog();

  /// Righe che non sono mosse (stato, batteria, comandi inviati). `moves` è il
  /// numero di mosse già nel registro quando la riga è arrivata: serve a
  /// metterla al posto giusto tra le mosse.
  final List<({int moves, String text})> _notes = [];

  GanEncrypter? _encrypter;
  StreamSubscription<Uint8List>? _valueSubscription;
  StreamSubscription<bool>? _connectionSubscription;
  String _status = AppStrings.bleTestConnecting;
  bool _ready = false;

  @override
  void initState() {
    super.initState();
    unawaited(_connect());
  }

  Future<void> _connect() async {
    final device = widget.device;
    try {
      final encrypter = GanEncrypter.forMac(device.deviceId);
      _encrypter = encrypter;
      _valueSubscription = UniversalBle.characteristicValueStream(
        device.deviceId,
        GanGen4.stateCharacteristic,
      ).listen((bytes) => _onNotification(encrypter, bytes));
      _connectionSubscription = UniversalBle.connectionStream(device.deviceId)
          .listen(_onConnectionChange);
      await device.connect();
      await device.discoverServices();
      await UniversalBle.subscribeNotifications(
        device.deviceId,
        GanGen4.service,
        GanGen4.stateCharacteristic,
      );
      if (!mounted) return;
      setState(() {
        _ready = true;
        _status = AppStrings.moveLogReady;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _status = AppStrings.bleTestError(e.toString()));
    }
  }

  void _onConnectionChange(bool connected) {
    if (connected || !mounted) return;
    setState(() {
      _ready = false;
      _status = AppStrings.moveLogDisconnected;
    });
  }

  void _onNotification(GanEncrypter encrypter, Uint8List bytes) {
    try {
      final events = parseGanGen4Message(encrypter.decrypt(bytes));
      if (events.isEmpty || !mounted) return;
      setState(() {
        _log.addMessage(events.whereType<GanMoveEvent>().toList());
        for (final event in events) {
          if (event is GanBatteryEvent) {
            _addNote(AppStrings.moveLogBatteryNote(event.level));
          } else if (event is GanFaceletsEvent) {
            _addNote(
              AppStrings.moveLogFaceletsNote(
                event.facelets,
                solved: event.facelets == _solvedFacelets,
              ),
            );
          }
        }
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _status = AppStrings.bleTestError(e.toString()));
    }
  }

  void _addNote(String text) =>
      _notes.add((moves: _log.entries.length, text: text));

  Future<void> _send(GanCommand command, String label) async {
    final encrypter = _encrypter;
    if (encrypter == null) return;
    setState(() => _addNote(AppStrings.moveLogSent(label)));
    try {
      await _write(encrypter.encrypt(buildGanGen4Command(command)));
    } catch (e) {
      if (!mounted) return;
      setState(() => _status = AppStrings.bleTestError(e.toString()));
    }
  }

  Future<void> _write(Uint8List message) async {
    final deviceId = widget.device.deviceId;
    try {
      await UniversalBle.write(
        deviceId,
        GanGen4.service,
        GanGen4.commandCharacteristic,
        message,
      );
    } catch (_) {
      // Se la caratteristica non accetta la scrittura con risposta si riprova
      // senza risposta; un errore vero (cubo disconnesso) torna a _send.
      await UniversalBle.write(
        deviceId,
        GanGen4.service,
        GanGen4.commandCharacteristic,
        message,
        withoutResponse: true,
      );
    }
  }

  List<String> _lines() {
    Iterable<String> notesAt(int moves) =>
        _notes.where((note) => note.moves == moves).map((note) => note.text);

    final entries = _log.entries;
    final lines = <String>[];
    for (var i = 0; i < entries.length; i++) {
      final entry = entries[i];
      lines.addAll(notesAt(i));
      lines.add(
        AppStrings.moveLogRow(
          message: entry.message,
          serial: entry.serial,
          move: entry.move,
          cubeTimestamp: entry.cubeTimestamp,
          delta: entry.delta,
        ),
      );
    }
    lines.addAll(notesAt(entries.length));
    return lines;
  }

  void _clear() => setState(() {
    _log.clear();
    _notes.clear();
  });

  Future<void> _copy() async {
    await Clipboard.setData(ClipboardData(text: _lines().join('\n')));
    if (!mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(const SnackBar(content: Text(AppStrings.moveLogCopied)));
  }

  Future<void> _disconnect() async {
    try {
      await widget.device.disconnect();
    } catch (_) {
      // Se la connessione non è mai riuscita non c'è niente da chiudere.
    }
  }

  @override
  void dispose() {
    unawaited(_valueSubscription?.cancel());
    unawaited(_connectionSubscription?.cancel());
    unawaited(_disconnect());
    super.dispose();
  }

  Widget _commandButton(String label, GanCommand command) => TextButton(
    onPressed: _ready ? () => _send(command, label) : null,
    child: Text(label),
  );

  @override
  Widget build(BuildContext context) {
    final lines = _lines();
    final entries = _log.entries;
    return Scaffold(
      appBar: AppBar(title: const Text(AppStrings.moveLogTitle)),
      body: Column(
        children: [
          Padding(padding: const EdgeInsets.all(16), child: Text(_status)),
          if (entries.isNotEmpty)
            Text(
              AppStrings.moveLogSummary(
                count: entries.length,
                lastSerial: entries.last.serial,
              ),
            ),
          Wrap(
            alignment: WrapAlignment.center,
            children: [
              TextButton(
                onPressed: _clear,
                child: const Text(AppStrings.moveLogClear),
              ),
              TextButton(
                onPressed: lines.isEmpty ? null : _copy,
                child: const Text(AppStrings.moveLogCopy),
              ),
              _commandButton(
                AppStrings.moveLogStateLabel,
                GanCommand.requestFacelets,
              ),
              _commandButton(
                AppStrings.moveLogBatteryLabel,
                GanCommand.requestBattery,
              ),
              _commandButton(
                AppStrings.moveLogResetLabel,
                GanCommand.requestReset,
              ),
            ],
          ),
          Expanded(
            child: lines.isEmpty
                ? const Center(child: Text(AppStrings.moveLogEmpty))
                : ListView(
                    reverse: true,
                    padding: const EdgeInsets.all(16),
                    children: [
                      for (final line in lines.reversed)
                        Text(
                          line,
                          style: const TextStyle(fontFamily: 'monospace'),
                        ),
                    ],
                  ),
          ),
        ],
      ),
    );
  }
}
