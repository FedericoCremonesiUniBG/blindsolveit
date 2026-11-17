/// Scrive l'istante di salvataggio di una solve come lo mostrano lo storico e
/// la revisione: `17/11/2026 20:16`, nell'ora locale del telefono.
String formatSavedAt(DateTime savedAt) {
  final local = savedAt.toLocal();
  String two(int value) => value.toString().padLeft(2, '0');
  return '${two(local.day)}/${two(local.month)}/${local.year} '
      '${two(local.hour)}:${two(local.minute)}';
}
