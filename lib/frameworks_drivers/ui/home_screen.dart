import 'package:flutter/material.dart';

import 'package:blindsolveit/frameworks_drivers/ui/app_strings.dart';
import 'package:blindsolveit/frameworks_drivers/ui/connection_screen.dart';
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
            // Accesso alla schermata di connessione (navigazione vera in F5)
            FilledButton(
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => const ConnectionScreen()),
              ),
              child: const Text(AppStrings.connectionOpen),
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
