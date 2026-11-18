import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:blindsolveit/frameworks_drivers/app/review_providers.dart';
import 'package:blindsolveit/frameworks_drivers/ui/app_strings.dart';

/// Chiede conferma e poi elimina la solve [id] dal deposito: lo fanno lo
/// storico e la revisione, che la chiude se l'eliminazione riesce.
///
/// Dà vero se la solve non c'è più (eliminata adesso o già assente), falso se
/// l'utente ha annullato o se il database ha dato errore. Un messaggio in basso
/// dice com'è andata; lo storico si rilegge da solo.
Future<bool> deleteAttemptAfterConfirm(
  BuildContext context,
  WidgetRef ref,
  int id,
) async {
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      title: const Text(AppStrings.deleteConfirmTitle),
      content: const Text(AppStrings.deleteConfirmBody),
      actions: [
        TextButton(
          key: const ValueKey('delete-cancel'),
          onPressed: () => Navigator.of(dialogContext).pop(false),
          child: const Text(AppStrings.deleteCancel),
        ),
        TextButton(
          key: const ValueKey('delete-confirm'),
          onPressed: () => Navigator.of(dialogContext).pop(true),
          child: const Text(AppStrings.deleteConfirm),
        ),
      ],
    ),
  );
  if (confirmed != true || !context.mounted) {
    return false;
  }
  final messenger = ScaffoldMessenger.of(context);
  try {
    await ref.read(deleteAttemptProvider)(id);
  } on Object {
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(const SnackBar(content: Text(AppStrings.deleteFailed)));
    return false;
  }
  messenger
    ..hideCurrentSnackBar()
    ..showSnackBar(const SnackBar(content: Text(AppStrings.deleteDone)));
  return true;
}
