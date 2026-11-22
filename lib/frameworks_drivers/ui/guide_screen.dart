import 'package:flutter/material.dart';

import 'package:blindsolveit/entities/overview_page.dart';
import 'package:blindsolveit/frameworks_drivers/ui/app_strings.dart';
import 'package:blindsolveit/frameworks_drivers/ui/app_theme.dart';
import 'package:blindsolveit/frameworks_drivers/ui/dashed_outline.dart';
import 'package:blindsolveit/frameworks_drivers/ui/overview_page_screen.dart';
import 'package:blindsolveit/frameworks_drivers/ui/screen_body.dart';
import 'package:blindsolveit/frameworks_drivers/ui/tutorial_screen.dart';
import 'package:blindsolveit/use_cases/content_service.dart';

/// La chiave della voce di una schermata della panoramica.
Key guidePageKey(OverviewPage page) => ValueKey('guide-page-${page.name}');

/// La chiave della voce del tutorial.
const guideTutorialKey = ValueKey('guide-tutorial');

/// L'icona di una schermata della panoramica.
IconData _iconOf(OverviewPage page) => switch (page) {
  OverviewPage.home => Icons.home_outlined,
  OverviewPage.connection => Icons.bluetooth,
  OverviewPage.cube => Icons.view_in_ar,
  OverviewPage.attempt => Icons.timer_outlined,
  OverviewPage.history => Icons.history,
  OverviewPage.review => Icons.replay,
  OverviewPage.transcription => Icons.edit_note,
  OverviewPage.algorithms => Icons.list_alt,
  OverviewPage.associations => Icons.sort_by_alpha,
  OverviewPage.data => Icons.import_export,
};

/// La sezione Guida (card #77): la panoramica delle schermate dell'app, con
/// una voce per ogni schermata, e il tutorial del metodo Old Pochmann.
///
/// Ogni voce apre la sua schermata di sola lettura. Come le altre schermate
/// delle sezioni, non ha barra in basso né collegamenti ad altre sezioni, e
/// non usa il cubo connesso.
class GuideScreen extends StatelessWidget {
  const GuideScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final content = ContentService();
    return Scaffold(
      appBar: AppBar(title: const Text(AppStrings.sectionGuide)),
      body: ScreenBody(
        child: ListView(
          padding: const EdgeInsets.all(AppSpacing.medium),
          children: [
            Text(
              AppStrings.guideOverviewHeading,
              style: theme.textTheme.titleLarge,
            ),
            const SizedBox(height: AppSpacing.small),
            const Text(AppStrings.guideOverviewIntro),
            const SizedBox(height: AppSpacing.small),
            for (final page in content.overviewPages)
              _PageEntry(
                page: page,
                onTap: () => _open(context, OverviewPageScreen(page: page)),
              ),
            const SizedBox(height: AppSpacing.large),
            Text(
              AppStrings.guideTutorialHeading,
              style: theme.textTheme.titleLarge,
            ),
            const SizedBox(height: AppSpacing.small),
            Card(
              child: ListTile(
                key: guideTutorialKey,
                leading: const Icon(Icons.school_outlined),
                title: const Text(AppStrings.tutorialTitle),
                subtitle: const Text(AppStrings.guideTutorialSummary),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => _open(context, const TutorialScreen()),
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _open(BuildContext context, Widget screen) {
    Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => screen));
  }
}

/// La voce di una schermata della panoramica: più piccola delle schede delle
/// sezioni e con il contorno tratteggiato, perché si veda subito che è la
/// descrizione di una schermata e non la schermata.
class _PageEntry extends StatelessWidget {
  const _PageEntry({required this.page, required this.onTap});

  /// Il raggio degli angoli del contorno, e quello che ritaglia l'effetto del
  /// tocco.
  static const double radius = 12;

  final OverviewPage page;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.small / 2),
      child: DashedOutline(
        radius: radius,
        child: ListTile(
          key: guidePageKey(page),
          dense: true,
          visualDensity: VisualDensity.compact,
          shape: const RoundedRectangleBorder(
            borderRadius: BorderRadius.all(Radius.circular(radius)),
          ),
          contentPadding: const EdgeInsets.symmetric(horizontal: 12),
          minLeadingWidth: 24,
          horizontalTitleGap: 12,
          titleTextStyle: theme.textTheme.titleSmall,
          subtitleTextStyle: theme.textTheme.bodySmall?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
          leading: Icon(_iconOf(page), size: 20),
          title: Text(AppStrings.overviewPageTitle(page)),
          subtitle: Text(AppStrings.overviewPageSummary(page)),
          trailing: const Icon(Icons.chevron_right, size: 20),
          onTap: onTap,
        ),
      ),
    );
  }
}
