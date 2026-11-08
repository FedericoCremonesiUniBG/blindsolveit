import 'package:flutter/material.dart';

import 'package:blindsolveit/frameworks_drivers/ui/app_strings.dart';
import 'package:blindsolveit/frameworks_drivers/ui/app_theme.dart';
import 'package:blindsolveit/frameworks_drivers/ui/connection_screen.dart';
import 'package:blindsolveit/frameworks_drivers/ui/live_cube_view.dart';
import 'package:blindsolveit/frameworks_drivers/ui/screen_body.dart';

/// La schermata della vista del cubo: il cubo connesso in 3D, che segue il
/// cubo vero mossa per mossa.
///
/// Il pulsante del Bluetooth nella barra apre la schermata di connessione, per
/// connettere il cubo o controllarne lo stato.
class CubeScreen extends StatelessWidget {
  const CubeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text(AppStrings.sectionCube),
        actions: [
          IconButton(
            icon: const Icon(Icons.bluetooth),
            tooltip: AppStrings.connectionOpen,
            onPressed: () => ConnectionScreen.open(context),
          ),
        ],
      ),
      body: const ScreenBody(
        child: SingleChildScrollView(
          padding: EdgeInsets.all(AppSpacing.medium),
          child: LiveCubeView(),
        ),
      ),
    );
  }
}
