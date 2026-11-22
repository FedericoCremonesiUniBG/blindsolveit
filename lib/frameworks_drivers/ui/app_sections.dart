import 'package:flutter/material.dart';

import 'package:blindsolveit/frameworks_drivers/ui/app_strings.dart';
import 'package:blindsolveit/frameworks_drivers/ui/attempt_screen.dart';
import 'package:blindsolveit/frameworks_drivers/ui/cube_screen.dart';
import 'package:blindsolveit/frameworks_drivers/ui/data_screen.dart';
import 'package:blindsolveit/frameworks_drivers/ui/guide_screen.dart';
import 'package:blindsolveit/frameworks_drivers/ui/setup_moves_screen.dart';
import 'package:blindsolveit/frameworks_drivers/ui/solve_history_screen.dart';
import 'package:blindsolveit/frameworks_drivers/ui/transcription_screen.dart';
import 'package:blindsolveit/frameworks_drivers/ui/word_associations_screen.dart';

/// Una sezione dell'app, come la elenca la schermata iniziale.
///
/// Con [builder] la sezione è disponibile e il tocco apre la schermata che
/// costruisce. Senza, la sezione è prevista ma non ancora realizzata: la
/// schermata iniziale la mostra spenta, con la scritta "In arrivo".
///
/// Con [startsGroup] la schermata iniziale stacca la sezione da quelle prima
/// con uno spazio, come stacca da loro la scheda del cubo: la guida non è
/// un'attività sui dati ma serve a usare l'app, e sta in un gruppo a parte.
final class AppSection {
  const AppSection({
    required this.title,
    required this.description,
    required this.icon,
    this.builder,
    this.startsGroup = false,
  });

  /// Il nome della sezione.
  final String title;

  /// Una riga che dice a che cosa serve.
  final String description;

  final IconData icon;

  /// La schermata della sezione, o `null` se non è ancora disponibile.
  final WidgetBuilder? builder;

  /// Vero se la sezione apre un gruppo nuovo: la schermata iniziale la mette
  /// più in basso delle sezioni prima, con lo stesso spazio che c'è tra la
  /// scheda del cubo e la prima sezione.
  final bool startsGroup;

  /// Vero se la sezione si può aprire.
  bool get isAvailable => builder != null;
}

/// Le sezioni dell'app, nell'ordine in cui la schermata iniziale le elenca.
///
/// Sono tutte quelle del piano, anche quelle delle fasi che devono ancora
/// venire: le schermate di F6, F7 e F8 si appoggiano a questa struttura, e
/// ogni card che ne realizza una le dà il suo `builder` qui, senza toccare
/// la schermata iniziale. Lo storico delle solve (card #73) apre la revisione
/// di una solve sopra di sé, e la revisione non ha collegamenti ad altre
/// sezioni.
///
/// Ogni sezione si apre sopra la schermata iniziale e, per tornare, bisogna
/// chiuderla: così non si può cominciare una seconda attività sulle mosse (un
/// tentativo, un esercizio, una trascrizione) mentre un'altra è in corso, come
/// chiede la regola di concorrenza del piano.
///
/// La regola vale solo se la schermata di un'attività non offre un modo per
/// aprirne un'altra: niente barra in basso, menu laterale o schede, e nessun
/// collegamento ad altre sezioni. Va rispettata anche dal collegamento alla
/// schermata di connessione: la schermata del tentativo non deve averlo,
/// perché da lì "Cubo risolto" cambierebbe lo stato del cubo a tentativo in
/// corso (nel tentativo è disabilitato, regola di concorrenza 3). L'unica
/// schermata che il tentativo apre è la revisione della solve appena salvata,
/// e solo a tentativo finito: è di sola lettura, ha una scena 3D sua e non
/// tocca il cubo connesso. La trascrizione delle mosse (card #74) è
/// un'attività come il tentativo: la sua schermata non ha collegamenti ad
/// altre sezioni, né alla schermata di connessione, e uscire toglie la
/// trascrizione in corso. La sezione delle setup moves e degli algoritmi (card
/// #75) ha la stessa struttura: l'elenco e la modifica di una voce non hanno
/// collegamenti ad altre sezioni, e la modifica apre solo la trascrizione per
/// scrivere le mosse dal cubo; la scelta dell'ambito dell'esercizio e
/// l'esercizio che si apre da lì (si eseguono le mosse sul cubo connesso e
/// l'app le controlla) hanno la stessa struttura, e per connettere il cubo
/// bisogna uscirne. La sezione delle associazioni tra lettere e parole (card
/// #76) ha ancora la stessa struttura: la schermata e la tabella che si apre
/// da lì non hanno collegamenti ad altre sezioni e non usano il cubo. Anche
/// la sezione dei dati (card #76), con l'esportazione e l'importazione per
/// categoria, ha la stessa struttura: non ha collegamenti ad altre sezioni, non
/// usa il cubo e i fogli del telefono che apre (salvataggio, scelta del file)
/// non toccano nessuna attività. La guida (card #77), con la panoramica delle
/// schermate e il tutorial, ha la stessa struttura: le sue schermate sono di
/// sola lettura (il tutorial ha una scena 3D sua), non hanno collegamenti ad
/// altre sezioni e non usano il cubo connesso. I test di
/// `one_activity_rule_test.dart`, di `transcription_screen_test.dart`, di
/// `setup_moves_screen_test.dart`, di `setup_moves_exercise_screen_test.dart`,
/// di `word_associations_screen_test.dart`, di `data_screen_test.dart`, di
/// `guide_screen_test.dart`, di `overview_page_screen_test.dart` e di
/// `tutorial_screen_test.dart` fissano la parte di navigazione.
abstract final class AppSections {
  static final List<AppSection> all = List.unmodifiable([
    AppSection(
      title: AppStrings.sectionCube,
      description: AppStrings.sectionCubeHint,
      icon: Icons.view_in_ar,
      builder: (_) => const CubeScreen(),
    ),
    AppSection(
      title: AppStrings.sectionAttempt,
      description: AppStrings.sectionAttemptHint,
      icon: Icons.timer,
      builder: (_) => const AttemptScreen(),
    ),
    AppSection(
      title: AppStrings.sectionReview,
      description: AppStrings.sectionReviewHint,
      icon: Icons.history,
      builder: (_) => const SolveHistoryScreen(),
    ),
    AppSection(
      title: AppStrings.sectionTranscription,
      description: AppStrings.sectionTranscriptionHint,
      icon: Icons.edit_note,
      builder: (_) => const TranscriptionScreen(),
    ),
    AppSection(
      title: AppStrings.sectionAlgorithms,
      description: AppStrings.sectionAlgorithmsHint,
      icon: Icons.list_alt,
      builder: (_) => const SetupMovesScreen(),
    ),
    AppSection(
      title: AppStrings.sectionAssociations,
      description: AppStrings.sectionAssociationsHint,
      icon: Icons.sort_by_alpha,
      builder: (_) => const WordAssociationsScreen(),
    ),
    AppSection(
      title: AppStrings.sectionData,
      description: AppStrings.sectionDataHint,
      icon: Icons.import_export,
      builder: (_) => const DataScreen(),
    ),
    AppSection(
      title: AppStrings.sectionGuide,
      description: AppStrings.sectionGuideHint,
      icon: Icons.school,
      builder: (_) => const GuideScreen(),
      startsGroup: true,
    ),
  ]);
}
