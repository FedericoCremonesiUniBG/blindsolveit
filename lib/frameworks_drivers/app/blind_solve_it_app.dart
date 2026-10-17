import 'package:flutter/material.dart';

import 'package:blindsolveit/frameworks_drivers/ui/app_strings.dart';
import 'package:blindsolveit/frameworks_drivers/ui/home_screen.dart';

class BlindSolveItApp extends StatelessWidget {
  const BlindSolveItApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: AppStrings.appTitle,
      theme: ThemeData(colorScheme: .fromSeed(seedColor: Colors.indigo)),
      home: const HomeScreen(),
    );
  }
}
