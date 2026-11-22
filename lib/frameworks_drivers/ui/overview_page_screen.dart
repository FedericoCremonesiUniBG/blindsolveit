import 'package:flutter/material.dart';

import 'package:blindsolveit/entities/overview_page.dart';
import 'package:blindsolveit/frameworks_drivers/ui/app_strings.dart';
import 'package:blindsolveit/frameworks_drivers/ui/app_theme.dart';
import 'package:blindsolveit/frameworks_drivers/ui/overview_replica.dart';
import 'package:blindsolveit/frameworks_drivers/ui/screen_body.dart';
import 'package:blindsolveit/use_cases/content_service.dart';

const _counterKey = ValueKey('overview-counter');
const _labelKey = ValueKey('overview-label');
const _textKey = ValueKey('overview-text');
const _previousKey = ValueKey('overview-previous');
const _nextKey = ValueKey('overview-next');

/// La chiave del numero della zona in evidenza (`Zona 2 di 4`).
const overviewCounterKey = _counterKey;

/// La chiave del nome della zona in evidenza.
const overviewLabelKey = _labelKey;

/// La chiave del testo che spiega la zona in evidenza.
const overviewTextKey = _textKey;

/// La chiave del pulsante della zona precedente.
const overviewPreviousKey = _previousKey;

/// La chiave del pulsante della zona successiva.
const overviewNextKey = _nextKey;

/// La panoramica di una schermata dell'app: in alto il testo della zona in
/// evidenza e, sotto, la replica della schermata con dati d'esempio (card
/// #77).
///
/// Si passa da una zona all'altra con i due pulsanti o toccando una zona della
/// replica; si parte dalla prima. Il pannello con il numero, i pulsanti e il
/// testo sta fermo in alto e solo la replica scorre: la zona scelta si porta
/// da sola in vista. I pulsanti stanno sopra il nome della zona, così non si
/// spostano quando il nome o il testo vanno a capo.
///
/// La replica usa gli stessi componenti delle schermate vere ma non mostra né
/// il cubo connesso né i dati dell'utente, e la schermata non ha collegamenti
/// ad altre sezioni, come le altre schermate delle sezioni.
class OverviewPageScreen extends StatefulWidget {
  const OverviewPageScreen({required this.page, super.key});

  /// La schermata descritta.
  final OverviewPage page;

  @override
  State<OverviewPageScreen> createState() => _OverviewPageScreenState();
}

class _OverviewPageScreenState extends State<OverviewPageScreen> {
  late final List<OverviewZone> _zones;
  int _selected = 0;

  @override
  void initState() {
    super.initState();
    _zones = ContentService().overviewZones(widget.page);
  }

  void _select(int index) {
    setState(() => _selected = index);
  }

  @override
  Widget build(BuildContext context) {
    final title = AppStrings.overviewPageTitle(widget.page);
    return Scaffold(
      appBar: AppBar(title: Text(title)),
      body: ScreenBody(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _ZonePanel(zones: _zones, selected: _selected, onSelected: _select),
            const Divider(height: 1),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.all(AppSpacing.medium),
                children: [
                  Text(AppStrings.overviewPageSummary(widget.page)),
                  const SizedBox(height: AppSpacing.medium),
                  OverviewReplica(
                    title: title,
                    zones: _zones,
                    selected: _selected,
                    onSelected: _select,
                  ),
                  const SizedBox(height: AppSpacing.medium),
                  Text(
                    AppStrings.overviewReplicaNote,
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Il pannello fermo in alto: il numero della zona in evidenza, i due
/// pulsanti per cambiarla, il suo nome e il suo testo. I pulsanti stanno sopra
/// il nome, perché non si spostino quando il nome o il testo vanno a capo.
///
/// Occupa al massimo [maxHeightFraction] dell'altezza dello schermo; oltre,
/// il suo contenuto scorre, e alla replica resta spazio.
class _ZonePanel extends StatelessWidget {
  const _ZonePanel({
    required this.zones,
    required this.selected,
    required this.onSelected,
  });

  static const maxHeightFraction = 0.45;

  final List<OverviewZone> zones;
  final int selected;
  final ValueChanged<int> onSelected;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final zone = zones[selected];
    final maxHeight = MediaQuery.sizeOf(context).height * maxHeightFraction;
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.medium,
        AppSpacing.medium,
        AppSpacing.medium,
        AppSpacing.small,
      ),
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: maxHeight),
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                AppStrings.overviewZoneOf(selected + 1, zones.length),
                key: _counterKey,
                textAlign: TextAlign.center,
                style: textTheme.labelLarge,
              ),
              const SizedBox(height: AppSpacing.small),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      key: _previousKey,
                      onPressed: selected == 0
                          ? null
                          : () => onSelected(selected - 1),
                      child: const Text(AppStrings.overviewPreviousZone),
                    ),
                  ),
                  const SizedBox(width: AppSpacing.small),
                  Expanded(
                    child: FilledButton(
                      key: _nextKey,
                      onPressed: selected == zones.length - 1
                          ? null
                          : () => onSelected(selected + 1),
                      child: const Text(AppStrings.overviewNextZone),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.medium),
              Text(
                AppStrings.overviewZoneLabel(zone),
                key: _labelKey,
                style: textTheme.titleLarge,
              ),
              const SizedBox(height: AppSpacing.small),
              Text(AppStrings.overviewZoneText(zone), key: _textKey),
            ],
          ),
        ),
      ),
    );
  }
}
