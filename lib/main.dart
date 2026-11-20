import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:blindsolveit/frameworks_drivers/app/blind_solve_it_app.dart';
import 'package:blindsolveit/frameworks_drivers/app/restore_preferences.dart';

Future<void> main() async {
  // Il database usa il canale della piattaforma: serve il binding prima di
  // rimettere le preferenze salvate.
  WidgetsFlutterBinding.ensureInitialized();
  final container = ProviderContainer();
  await restoreUserPreferences(container);
  runApp(
    UncontrolledProviderScope(
      container: container,
      child: const BlindSolveItApp(),
    ),
  );
}
