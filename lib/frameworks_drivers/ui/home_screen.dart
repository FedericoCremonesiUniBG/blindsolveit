import 'package:flutter/material.dart';

import 'package:blindsolveit/frameworks_drivers/ui/app_strings.dart';
import 'package:blindsolveit/frameworks_drivers/ui/connection_screen.dart';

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
          ],
        ),
      ),
    );
  }
}
