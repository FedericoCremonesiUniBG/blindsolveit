import 'package:flutter/material.dart';

import 'package:blindsolveit/frameworks_drivers/ui/app_strings.dart';

class BlindSolveItApp extends StatelessWidget {
  const BlindSolveItApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: AppStrings.appTitle,
      theme: ThemeData(colorScheme: .fromSeed(seedColor: Colors.indigo)),
      home: Scaffold(
        appBar: AppBar(title: const Text(AppStrings.appTitle)),
        body: const Center(child: Text(AppStrings.underConstruction)),
      ),
    );
  }
}
