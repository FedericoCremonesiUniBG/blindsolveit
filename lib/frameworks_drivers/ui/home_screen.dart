import 'package:flutter/material.dart';

import 'package:blindsolveit/frameworks_drivers/ui/app_strings.dart';
import 'package:blindsolveit/frameworks_drivers/ui/ble_scan_test_screen.dart';
import 'package:blindsolveit/frameworks_drivers/ui/cuber_test_screen.dart';

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text(AppStrings.appTitle)),
      body: Center(
        child: Column(
          mainAxisAlignment: .center,
          children: [
            const Text(AppStrings.underConstruction),
            const SizedBox(height: 16),
            // Provvisorio (card #7): accesso alla schermata di prova del Bluetooth
            FilledButton(
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => const BleScanTestScreen()),
              ),
              child: const Text(AppStrings.bleTestTitle),
            ),
            const SizedBox(height: 8),
            // Provvisorio (card #16): accesso alla schermata di prova di cuber
            FilledButton(
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => const CuberTestScreen()),
              ),
              child: const Text(AppStrings.cuberTestTitle),
            ),
          ],
        ),
      ),
    );
  }
}
