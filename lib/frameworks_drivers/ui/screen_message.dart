import 'package:flutter/material.dart';

import 'package:blindsolveit/frameworks_drivers/ui/app_theme.dart';

/// Un messaggio al centro di una schermata, per quando non c'è altro da
/// mostrare: una lettura che fallisce, un elenco vuoto, una solve che non
/// esiste.
class ScreenMessage extends StatelessWidget {
  const ScreenMessage(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(AppSpacing.medium),
      child: Center(child: Text(text, textAlign: TextAlign.center)),
    );
  }
}
