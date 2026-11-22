import 'dart:async';

import 'package:flutter/material.dart';

import 'package:blindsolveit/entities/overview_page.dart';
import 'package:blindsolveit/frameworks_drivers/ui/app_strings.dart';
import 'package:blindsolveit/frameworks_drivers/ui/app_theme.dart';
import 'package:blindsolveit/frameworks_drivers/ui/overview_replica_parts.dart';
import 'package:blindsolveit/frameworks_drivers/ui/overview_replicas_solves.dart';
import 'package:blindsolveit/frameworks_drivers/ui/overview_replicas_start.dart';
import 'package:blindsolveit/frameworks_drivers/ui/overview_replicas_training.dart';

/// La chiave della zona numero [index] (da 0) della replica.
Key overviewZoneKey(int index) => ValueKey('overview-zone-$index');

/// La chiave della barra del titolo della replica.
const overviewBarKey = ValueKey('overview-bar');

/// Vero se la replica della [zone] è la barra del titolo della schermata: la
/// vista del cubo ha il pulsante del Bluetooth nella barra, e quella zona è la
/// barra stessa, che per questo non si disegna una seconda volta.
bool overviewZoneIsBar(OverviewZone zone) => zone == OverviewZone.cubeBluetooth;

/// La replica della [zone]: gli stessi componenti della schermata vera, con i
/// dati d'esempio di `OverviewExample`.
Widget overviewZoneReplica(OverviewZone zone) => switch (zone.page) {
  OverviewPage.home => homeZoneReplica(zone),
  OverviewPage.connection => connectionZoneReplica(zone),
  OverviewPage.cube => cubeZoneReplica(zone),
  OverviewPage.attempt => attemptZoneReplica(zone),
  OverviewPage.history => historyZoneReplica(zone),
  OverviewPage.review => reviewZoneReplica(zone),
  OverviewPage.transcription => transcriptionZoneReplica(zone),
  OverviewPage.algorithms => algorithmsZoneReplica(zone),
  OverviewPage.associations => associationsZoneReplica(zone),
  OverviewPage.data => dataZoneReplica(zone),
};

/// Una schermata dell'app com'è fatta davvero, con dati d'esempio: la barra
/// del titolo e, una sotto l'altra, le repliche delle sue [zones].
///
/// La zona [selected] è in evidenza (con il bordo spesso) e le altre restano
/// attenuate, come in un faro puntato su una parte alla volta. Toccare una
/// zona chiama [onSelected] con il suo numero; quando la zona in evidenza
/// cambia, lo scorrimento che contiene la replica la porta in vista.
///
/// La replica è disegnata alla larghezza di uno schermo vero ([screenWidth]),
/// perché pulsanti e tastiere vadano a capo come nelle schermate vere, e poi
/// rimpicciolita ([scale]).
///
/// Le repliche non sono interattive: i pulsanti sono accesi ma non si possono
/// toccare, e non mostrano né il cubo vero né i dati dell'utente.
class OverviewReplica extends StatefulWidget {
  const OverviewReplica({
    required this.title,
    required this.zones,
    required this.selected,
    required this.onSelected,
    super.key,
  });

  /// La larghezza dello schermo a cui la replica è disegnata, in pixel
  /// logici: quella del Galaxy S24, perché i componenti vadano a capo come
  /// nelle schermate vere.
  static const double screenWidth = 411;

  /// Di quanto la replica è rimpicciolita: si disegna alla larghezza di uno
  /// schermo vero e poi si riduce, per lasciare più spazio alla spiegazione.
  /// Su uno schermo più stretto si riduce ancora, quanto serve.
  static const double scale = 0.75;

  /// Il margine tra il bordo della replica e quello di una zona. Con il
  /// riempimento interno della zona fa il margine delle schermate vere
  /// ([AppSpacing.medium]), così il contenuto è largo quanto in una schermata
  /// vera.
  static const double zoneMargin = 4;

  /// La larghezza del contenuto di una zona: quella dello schermo meno il
  /// margine delle schermate vere.
  static const double contentWidth = screenWidth - 2 * AppSpacing.medium;

  /// Lo spessore del bordo della zona in evidenza (le altre lo hanno
  /// trasparente, per non spostare niente quando la zona cambia).
  static const double selectedBorderWidth = 3;

  /// Quanto restano visibili le zone che non sono in evidenza.
  static const double dimmedOpacity = 0.4;

  /// La durata dello scorrimento verso la zona in evidenza.
  static const Duration scrollDuration = Duration(milliseconds: 250);

  /// Il titolo della schermata, scritto nella barra.
  final String title;

  /// Le zone, dall'alto in basso.
  final List<OverviewZone> zones;

  /// Il numero (da 0) della zona in evidenza.
  final int selected;

  /// Chiamata con il numero della zona toccata.
  final ValueChanged<int> onSelected;

  @override
  State<OverviewReplica> createState() => _OverviewReplicaState();
}

class _OverviewReplicaState extends State<OverviewReplica> {
  /// Una chiave per zona, per sapere dov'è quando va portata in vista.
  late final List<GlobalKey> _zoneKeys = List.generate(
    widget.zones.length,
    (_) => GlobalKey(),
  );

  @override
  void didUpdateWidget(OverviewReplica oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.selected != widget.selected) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _showSelected());
    }
  }

  /// Porta la zona in evidenza in cima allo spazio visibile, se la replica sta
  /// dentro uno scorrimento.
  void _showSelected() {
    if (!mounted) {
      return;
    }
    final zoneContext = _zoneKeys[widget.selected].currentContext;
    if (zoneContext == null) {
      return;
    }
    unawaited(
      Scrollable.ensureVisible(
        zoneContext,
        alignment: 0,
        duration: OverviewReplica.scrollDuration,
        curve: Curves.easeInOut,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final zones = widget.zones;
    final isHome = zones.isNotEmpty && zones.first.page == OverviewPage.home;
    final hasBarZone = zones.isNotEmpty && overviewZoneIsBar(zones.first);
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(
          maxWidth: OverviewReplica.screenWidth * OverviewReplica.scale,
        ),
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: SizedBox(
            width: OverviewReplica.screenWidth,
            child: DecoratedBox(
              // Il bordo sta sopra al contenuto, perché il riempimento dello
              // schermo non lo copra.
              position: DecorationPosition.foreground,
              decoration: BoxDecoration(
                border: Border.all(color: scheme.outline, width: 2),
                borderRadius: BorderRadius.circular(16),
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(14),
                child: Material(
                  color: scheme.surface,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (!hasBarZone)
                        OverviewBar(
                          key: overviewBarKey,
                          title: widget.title,
                          hasBack: !isHome,
                        ),
                      for (var i = 0; i < zones.length; i++) _zone(scheme, i),
                      const SizedBox(height: OverviewReplica.zoneMargin),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _zone(ColorScheme scheme, int index) {
    final zone = widget.zones[index];
    final isSelected = index == widget.selected;
    final isBar = overviewZoneIsBar(zone);
    return Padding(
      padding: isBar
          ? EdgeInsets.zero
          : const EdgeInsets.fromLTRB(
              OverviewReplica.zoneMargin,
              OverviewReplica.zoneMargin,
              OverviewReplica.zoneMargin,
              0,
            ),
      child: Semantics(
        button: true,
        selected: isSelected,
        label: AppStrings.overviewZoneLabel(zone),
        excludeSemantics: true,
        onTap: () => widget.onSelected(index),
        child: GestureDetector(
          key: overviewZoneKey(index),
          behavior: HitTestBehavior.opaque,
          onTap: () => widget.onSelected(index),
          child: DecoratedBox(
            key: _zoneKeys[index],
            decoration: BoxDecoration(
              border: Border.all(
                color: isSelected ? scheme.primary : Colors.transparent,
                width: OverviewReplica.selectedBorderWidth,
              ),
              borderRadius: BorderRadius.circular(isBar ? 0 : 12),
            ),
            child: Padding(
              padding: isBar
                  ? EdgeInsets.zero
                  : const EdgeInsets.symmetric(
                      horizontal:
                          AppSpacing.medium - OverviewReplica.zoneMargin,
                      vertical: AppSpacing.small,
                    ),
              child: Opacity(
                opacity: isSelected ? 1 : OverviewReplica.dimmedOpacity,
                child: IgnorePointer(child: overviewZoneReplica(zone)),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
