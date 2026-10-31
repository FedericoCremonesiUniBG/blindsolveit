import 'dart:isolate';

import 'package:cuber/cuber.dart' show Cube;
import 'package:flutter/foundation.dart' show kProfileMode, kReleaseMode;
import 'package:flutter/material.dart';

import 'package:blindsolveit/frameworks_drivers/ui/app_strings.dart';

/// Quanti cubi si risolvono a ogni pressione del pulsante.
const _batchSize = 5;

/// La modalità di compilazione: i tempi in debug non sono confrontabili con
/// quelli in release.
const _mode = kReleaseMode
    ? 'release'
    : kProfileMode
    ? 'profile'
    : 'debug';

/// Risolve [count] cubi mescolati con 20 mosse a caso. Per ognuno restituisce
/// il numero di mosse della soluzione (`null` se non la trova) e i
/// millisecondi impiegati. Gira in un isolate, quindi non blocca la schermata.
List<({int? moves, int milliseconds})> _solveBatch(int count) {
  final results = <({int? moves, int milliseconds})>[];
  for (var i = 0; i < count; i++) {
    final stopwatch = Stopwatch()..start();
    final solution = Cube.scrambled().solve();
    results.add((
      moves: solution?.length,
      milliseconds: stopwatch.elapsedMilliseconds,
    ));
  }
  return results;
}

class CuberTestScreen extends StatefulWidget {
  const CuberTestScreen({super.key});

  @override
  State<CuberTestScreen> createState() => _CuberTestScreenState();
}

class _CuberTestScreenState extends State<CuberTestScreen> {
  bool _running = false;
  List<String> _lines = [];

  Future<void> _run() async {
    setState(() {
      _running = true;
      _lines = [];
    });
    final stopwatch = Stopwatch()..start();
    try {
      final results = await Isolate.run(() => _solveBatch(_batchSize));
      if (!mounted) return;
      setState(() {
        _running = false;
        _lines = [
          for (var i = 0; i < results.length; i++)
            AppStrings.cuberTestRow(
              index: i + 1,
              moves: results[i].moves,
              milliseconds: results[i].milliseconds,
            ),
          AppStrings.cuberTestTotal(stopwatch.elapsedMilliseconds),
        ];
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _running = false;
        _lines = [AppStrings.cuberTestError(e.toString())];
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text(AppStrings.cuberTestTitle)),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(AppStrings.cuberTestMode(_mode)),
            const SizedBox(height: 16),
            FilledButton(
              onPressed: _running ? null : _run,
              child: const Text(AppStrings.cuberTestStart),
            ),
            const SizedBox(height: 16),
            if (_running) const LinearProgressIndicator(),
            for (final line in _lines)
              Text(line, style: const TextStyle(fontFamily: 'monospace')),
          ],
        ),
      ),
    );
  }
}
