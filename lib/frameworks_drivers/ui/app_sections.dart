import 'package:flutter/material.dart';

import 'package:blindsolveit/frameworks_drivers/ui/app_strings.dart';
import 'package:blindsolveit/frameworks_drivers/ui/cube_screen.dart';

/// Una sezione dell'app, come la elenca la schermata iniziale.
///
/// Con [builder] la sezione è disponibile e il tocco apre la schermata che
/// costruisce. Senza, la sezione è prevista ma non ancora realizzata: la
/// schermata iniziale la mostra spenta, con la scritta "In arrivo".
final class AppSection {
  const AppSection({
    required this.title,
    required this.description,
    required this.icon,
    this.builder,
  });

  /// Il nome della sezione.
  final String title;

  /// Una riga che dice a che cosa serve.
  final String description;

  final IconData icon;

  /// La schermata della sezione, o `null` se non è ancora disponibile.
  final WidgetBuilder? builder;

  /// Vero se la sezione si può aprire.
  bool get isAvailable => builder != null;
}

/// Le sezioni dell'app, nell'ordine in cui la schermata iniziale le elenca.
///
/// Sono tutte quelle del piano, anche quelle delle fasi che devono ancora
/// venire: le schermate di F6, F7 e F8 si appoggiano a questa struttura, e
/// ogni card che ne realizza una le dà il suo `builder` qui, senza toccare
/// la schermata iniziale.
///
/// Ogni sezione si apre sopra la schermata iniziale e, per tornare, bisogna
/// chiuderla: così non si può cominciare una seconda attività sulle mosse (un
/// tentativo, un esercizio, una trascrizione) mentre un'altra è in corso, come
/// chiede la regola di concorrenza del piano.
abstract final class AppSections {
  static final List<AppSection> all = List.unmodifiable([
    AppSection(
      title: AppStrings.sectionCube,
      description: AppStrings.sectionCubeHint,
      icon: Icons.view_in_ar,
      builder: (_) => const CubeScreen(),
    ),
    const AppSection(
      title: AppStrings.sectionAttempt,
      description: AppStrings.sectionAttemptHint,
      icon: Icons.timer,
    ),
    const AppSection(
      title: AppStrings.sectionReview,
      description: AppStrings.sectionReviewHint,
      icon: Icons.history,
    ),
    const AppSection(
      title: AppStrings.sectionTranscription,
      description: AppStrings.sectionTranscriptionHint,
      icon: Icons.edit_note,
    ),
    const AppSection(
      title: AppStrings.sectionAlgorithms,
      description: AppStrings.sectionAlgorithmsHint,
      icon: Icons.list_alt,
    ),
    const AppSection(
      title: AppStrings.sectionAssociations,
      description: AppStrings.sectionAssociationsHint,
      icon: Icons.sort_by_alpha,
    ),
    const AppSection(
      title: AppStrings.sectionData,
      description: AppStrings.sectionDataHint,
      icon: Icons.import_export,
    ),
    const AppSection(
      title: AppStrings.sectionGuide,
      description: AppStrings.sectionGuideHint,
      icon: Icons.school,
    ),
  ]);
}
