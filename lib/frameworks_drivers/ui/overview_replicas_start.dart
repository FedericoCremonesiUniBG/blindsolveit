import 'package:flutter/material.dart';

import 'package:blindsolveit/entities/overview_page.dart';
import 'package:blindsolveit/frameworks_drivers/ui/app_sections.dart';
import 'package:blindsolveit/frameworks_drivers/ui/app_strings.dart';
import 'package:blindsolveit/frameworks_drivers/ui/app_theme.dart';
import 'package:blindsolveit/frameworks_drivers/ui/flat_net_view.dart';
import 'package:blindsolveit/frameworks_drivers/ui/overview_example.dart';
import 'package:blindsolveit/frameworks_drivers/ui/overview_replica_parts.dart';
import 'package:blindsolveit/frameworks_drivers/ui/view_rotation_controls.dart';
import 'package:blindsolveit/interface_adapters/presenters/flat_net.dart';

// Le repliche delle zone della schermata iniziale, della connessione e della
// vista del cubo (card #77): gli stessi componenti delle schermate vere, con i
// dati di `OverviewExample`.

/// La replica della [zone] della schermata iniziale.
Widget homeZoneReplica(OverviewZone zone) => switch (zone) {
  OverviewZone.homeConnection => const _HomeConnection(),
  OverviewZone.homeSections => const _HomeSections(),
  _ => wrongZone(zone),
};

/// La replica della [zone] della schermata di connessione.
Widget connectionZoneReplica(OverviewZone zone) => switch (zone) {
  OverviewZone.connectionSearch => const _ConnectionSearch(),
  OverviewZone.connectionStatus => const _ConnectionStatus(),
  OverviewZone.connectionConfirm => const _ConnectionConfirm(),
  _ => wrongZone(zone),
};

/// La replica della [zone] della vista del cubo.
Widget cubeZoneReplica(OverviewZone zone) => switch (zone) {
  OverviewZone.cubeBluetooth => const OverviewBar(
    title: AppStrings.sectionCube,
    hasBluetooth: true,
  ),
  OverviewZone.cubeView => const ExampleCube3D(),
  OverviewZone.cubeRotation => ViewRotationControls(
    isTurned: false,
    onRotate: (_, _) {},
    onReset: noAction,
  ),
  _ => wrongZone(zone),
};

/// La scheda del cubo connesso, con il nome e la batteria.
class _HomeConnection extends StatelessWidget {
  const _HomeConnection();

  @override
  Widget build(BuildContext context) {
    return Card(
      child: ListTile(
        leading: const Icon(Icons.bluetooth_connected),
        title: Text(AppStrings.connectionConnected(OverviewExample.cubeName)),
        subtitle: Text(AppStrings.connectionBattery(OverviewExample.battery)),
        trailing: const Icon(Icons.chevron_right),
      ),
    );
  }
}

/// Le schede delle sezioni, quelle vere, con la guida staccata dalle altre.
class _HomeSections extends StatelessWidget {
  const _HomeSections();

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final section in AppSections.all) ...[
          if (section.startsGroup) const SizedBox(height: AppSpacing.large),
          Card(
            child: ListTile(
              leading: Icon(section.icon),
              title: Text(section.title),
              subtitle: Text(section.description),
              trailing: const Icon(Icons.chevron_right),
            ),
          ),
        ],
      ],
    );
  }
}

/// La ricerca in corso: le istruzioni, l'attesa, i cubi trovati e il
/// pulsante per fermarla.
class _ConnectionSearch extends StatelessWidget {
  const _ConnectionSearch();

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Text(AppStrings.connectionInstructions),
        const SizedBox(height: AppSpacing.medium),
        // L'attesa è ferma, a un quarto del giro: non deve animarsi per
        // sempre dentro la panoramica.
        const Row(
          children: [
            SizedBox(
              width: 20,
              height: 20,
              child: CircularProgressIndicator(strokeWidth: 2, value: 0.25),
            ),
            SizedBox(width: 12),
            Expanded(child: Text(AppStrings.connectionSearching)),
          ],
        ),
        const ListTile(title: Text(OverviewExample.cubeName)),
        const ListTile(title: Text(OverviewExample.otherCubeName)),
        const SizedBox(height: AppSpacing.small),
        OutlinedButton(
          onPressed: noAction,
          child: const Text(AppStrings.connectionStopSearch),
        ),
      ],
    );
  }
}

/// Il cubo connesso, con la batteria e il pulsante per disconnetterlo.
class _ConnectionStatus extends StatelessWidget {
  const _ConnectionStatus();

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(AppStrings.connectionConnected(OverviewExample.cubeName)),
        Text(AppStrings.connectionBattery(OverviewExample.battery)),
        const SizedBox(height: AppSpacing.medium),
        OutlinedButton(
          onPressed: noAction,
          child: const Text(AppStrings.connectionDisconnect),
        ),
      ],
    );
  }
}

/// La domanda sullo stato del cubo: lo sviluppo piatto e le due risposte.
class _ConnectionConfirm extends StatelessWidget {
  const _ConnectionConfirm();

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Text(AppStrings.connectionAskMatch),
        const SizedBox(height: AppSpacing.small),
        Center(
          child: FlatNetView(net: FlatNet.fromState(OverviewExample.cubeState)),
        ),
        const SizedBox(height: AppSpacing.medium),
        Row(
          children: [
            Expanded(
              child: FilledButton(
                onPressed: noAction,
                child: const Text(AppStrings.connectionMatchYes),
              ),
            ),
            const SizedBox(width: AppSpacing.small),
            Expanded(
              child: OutlinedButton(
                onPressed: noAction,
                child: const Text(AppStrings.connectionMatchNo),
              ),
            ),
          ],
        ),
      ],
    );
  }
}
