import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:universal_ble/universal_ble.dart';

import 'package:blindsolveit/frameworks_drivers/gan_driver/gan_constants.dart';
import 'package:blindsolveit/frameworks_drivers/gan_driver/gan_cube_events.dart';
import 'package:blindsolveit/frameworks_drivers/gan_driver/gan_encrypter.dart';
import 'package:blindsolveit/frameworks_drivers/gan_driver/gan_gen4_parser.dart';
import 'package:blindsolveit/frameworks_drivers/ui/app_strings.dart';
import 'package:blindsolveit/frameworks_drivers/ui/move_log.dart';

class MoveLogTestScreen extends StatefulWidget {
  const MoveLogTestScreen({required this.device, super.key});

  final BleDevice device;

  @override
  State<MoveLogTestScreen> createState() => _MoveLogTestScreenState();
}

class _MoveLogTestScreenState extends State<MoveLogTestScreen> {
  final MoveLog _log = MoveLog();
  StreamSubscription<Uint8List>? _valueSubscription;
  StreamSubscription<bool>? _connectionSubscription;
  String _status = AppStrings.bleTestConnecting;

  @override
  void initState() {
    super.initState();
    unawaited(_connect());
  }

  Future<void> _connect() async {
    final device = widget.device;
    try {
      final encrypter = GanEncrypter.forMac(device.deviceId);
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
      setState(() => _status = AppStrings.moveLogReady);
    } catch (e) {
      if (!mounted) return;
      setState(() => _status = AppStrings.bleTestError(e.toString()));
    }
  }

  void _onConnectionChange(bool connected) {
    if (connected || !mounted) return;
    setState(() => _status = AppStrings.moveLogDisconnected);
  }

  void _onNotification(GanEncrypter encrypter, Uint8List bytes) {
    try {
      final events = parseGanGen4Message(encrypter.decrypt(bytes));
      final moves = events.whereType<GanMoveEvent>().toList();
      if (moves.isEmpty || !mounted) return;
      setState(() => _log.addMessage(moves));
    } catch (e) {
      if (!mounted) return;
      setState(() => _status = AppStrings.bleTestError(e.toString()));
    }
  }

  List<String> _lines() {
    final lines = <String>[];
    int? previousGesture;
    for (final entry in _log.entries) {
      if (previousGesture != null && entry.gesture != previousGesture) {
        lines.add('');
      }
      lines.add(
        AppStrings.moveLogRow(
          gesture: entry.gesture,
          message: entry.message,
          serial: entry.serial,
          move: entry.move,
          cubeTimestamp: entry.cubeTimestamp,
          delta: entry.delta,
        ),
      );
      previousGesture = entry.gesture;
    }
    return lines;
  }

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

  @override
  Widget build(BuildContext context) {
    final lines = _lines();
    return Scaffold(
      appBar: AppBar(title: const Text(AppStrings.moveLogTitle)),
      body: Column(
        children: [
          Padding(padding: const EdgeInsets.all(16), child: Text(_status)),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              TextButton(
                onPressed: () => setState(_log.clear),
                child: const Text(AppStrings.moveLogClear),
              ),
              TextButton(
                onPressed: lines.isEmpty ? null : _copy,
                child: const Text(AppStrings.moveLogCopy),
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
