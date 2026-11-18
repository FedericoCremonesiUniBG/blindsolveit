import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'package:blindsolveit/frameworks_drivers/ui/app_strings.dart';

/// Mette [text] negli appunti e lo dice con un messaggio in basso. Un messaggio
/// ancora visibile di una copia precedente lascia il posto a questo.
Future<void> copyToClipboard(BuildContext context, String text) async {
  final messenger = ScaffoldMessenger.of(context);
  await Clipboard.setData(ClipboardData(text: text));
  messenger
    ..hideCurrentSnackBar()
    ..showSnackBar(const SnackBar(content: Text(AppStrings.reviewCopied)));
}

/// Un'icona che copia negli appunti il testo dato da [textOf].
///
/// Il testo si costruisce solo al tocco, così le schermate che si ridisegnano
/// spesso non lo ricalcolano a ogni passo della riproduzione.
class CopyButton extends StatelessWidget {
  const CopyButton({required this.textOf, required this.tooltip, super.key});

  /// Dà il testo da copiare, chiamata a ogni tocco.
  final String Function() textOf;

  /// La descrizione dell'icona, anche per chi legge lo schermo.
  final String tooltip;

  @override
  Widget build(BuildContext context) {
    return IconButton(
      icon: const Icon(Icons.copy),
      tooltip: tooltip,
      onPressed: () => copyToClipboard(context, textOf()),
    );
  }
}
