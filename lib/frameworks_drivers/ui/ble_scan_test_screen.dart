import 'dart:async';

import 'package:flutter/material.dart';
import 'package:universal_ble/universal_ble.dart';

import 'package:blindsolveit/frameworks_drivers/gan_driver/gan_mac.dart';
import 'package:blindsolveit/frameworks_drivers/ui/app_strings.dart';

/// Schermata provvisoria (card #7): cerca i cubi GAN e confronta l'indirizzo
/// della scansione con il MAC trasmesso nei dati del produttore.
/// Verrà sostituita dalla schermata di connessione di F3.
class BleScanTestScreen extends StatefulWidget {
  const BleScanTestScreen({super.key});

  @override
  State<BleScanTestScreen> createState() => _BleScanTestScreenState();
}

class _BleScanTestScreenState extends State<BleScanTestScreen> {
  final Map<String, BleDevice> _devices = {};
  StreamSubscription<BleDevice>? _scanSubscription;
  bool _scanning = false;
  String? _error;

  Future<void> _startScan() async {
    setState(() {
      _devices.clear();
      _error = null;
      _scanning = true;
    });
    try {
      await UniversalBle.requestPermissions();
      _scanSubscription = UniversalBle.scanStream.listen(_onDeviceFound);
      await UniversalBle.startScan(
        scanFilter: ScanFilter(withNamePrefix: ['GAN']),
      );
    } catch (e) {
      await _scanSubscription?.cancel();
      _scanSubscription = null;
      if (!mounted) return;
      setState(() {
        _error = e.toString();
        _scanning = false;
      });
    }
  }

  void _onDeviceFound(BleDevice device) {
    if (!mounted) return;
    setState(() => _devices[device.deviceId] = device);
  }

  Future<void> _stopScan() async {
    await _scanSubscription?.cancel();
    _scanSubscription = null;
    await UniversalBle.stopScan();
    if (!mounted) return;
    setState(() => _scanning = false);
  }

  @override
  void dispose() {
    unawaited(_scanSubscription?.cancel());
    unawaited(UniversalBle.stopScan());
    super.dispose();
  }

  String? _advertisedMac(BleDevice device) {
    for (final data in device.manufacturerDataList) {
      final mac = ganMacFromManufacturerData(data.companyId, data.payload);
      if (mac != null) return mac;
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final devices = _devices.values.toList();
    return Scaffold(
      appBar: AppBar(title: const Text(AppStrings.bleTestTitle)),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(16),
            child: FilledButton(
              onPressed: _scanning ? _stopScan : _startScan,
              child: Text(
                _scanning
                    ? AppStrings.bleTestStopScan
                    : AppStrings.bleTestStartScan,
              ),
            ),
          ),
          if (_error != null) Text(AppStrings.bleTestError(_error!)),
          Expanded(
            child: devices.isEmpty
                ? const Center(child: Text(AppStrings.bleTestNoDevices))
                : ListView(
                    children: [
                      for (final device in devices) _deviceCard(device),
                    ],
                  ),
          ),
        ],
      ),
    );
  }

  Widget _deviceCard(BleDevice device) {
    final mac = _advertisedMac(device);
    final match =
        mac != null && mac.toLowerCase() == device.deviceId.toLowerCase();
    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              device.name ?? '-',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            Text(AppStrings.bleTestScanAddress(device.deviceId)),
            Text(AppStrings.bleTestAdvertisedMac(mac)),
            Text(AppStrings.bleTestMacMatch(match)),
            for (final data in device.manufacturerDataList)
              Text(
                AppStrings.bleTestManufacturerData(
                  '${data.companyId.toRadixString(16).padLeft(4, '0')} '
                  '${data.payloadRadix16}',
                ),
              ),
          ],
        ),
      ),
    );
  }
}
