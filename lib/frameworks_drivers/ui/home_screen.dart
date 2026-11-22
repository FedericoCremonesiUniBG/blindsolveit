import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:blindsolveit/frameworks_drivers/app/cube_providers.dart';
import 'package:blindsolveit/frameworks_drivers/ui/app_sections.dart';
import 'package:blindsolveit/frameworks_drivers/ui/app_strings.dart';
import 'package:blindsolveit/frameworks_drivers/ui/app_theme.dart';
import 'package:blindsolveit/frameworks_drivers/ui/connection_screen.dart';
import 'package:blindsolveit/frameworks_drivers/ui/screen_body.dart';
import 'package:blindsolveit/interface_adapters/presenters/connection_view_state.dart';
import 'package:blindsolveit/use_cases/connection_status.dart';

/// La schermata iniziale: lo stato della connessione al cubo e l'elenco delle
/// sezioni dell'app.
///
/// È il punto da cui si apre ogni altra schermata, una sopra l'altra: per
/// tornare qui bisogna chiudere quella aperta. Le sezioni sono quelle di
/// [AppSections], o quelle date in [sections] (le usano i test): una
/// disponibile apre la sua schermata, una non ancora realizzata è spenta e
/// porta la scritta "In arrivo". Una sezione che apre un gruppo nuovo
/// ([AppSection.startsGroup], la guida) è staccata dalle prima con lo stesso
/// spazio che c'è tra la scheda del cubo e la prima sezione.
///
/// Non decide niente: della connessione mostra l'ultimo stato del
/// `ConnectionPresenter` e rimanda alla schermata di connessione.
class HomeScreen extends ConsumerWidget {
  const HomeScreen({this.sections, super.key});

  /// Le sezioni da elencare. Senza, quelle dell'app ([AppSections.all]).
  final List<AppSection>? sections;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final presenter = ref.watch(connectionPresenterProvider);
    return Scaffold(
      appBar: AppBar(title: const Text(AppStrings.appTitle)),
      body: ScreenBody(
        child: ListView(
          padding: const EdgeInsets.all(AppSpacing.medium),
          children: [
            StreamBuilder<ConnectionViewState>(
              stream: presenter.changes,
              initialData: presenter.state,
              builder: (context, snapshot) {
                return _ConnectionCard(state: snapshot.requireData);
              },
            ),
            const SizedBox(height: AppSpacing.large),
            for (final section in sections ?? AppSections.all) ...[
              if (section.startsGroup) const SizedBox(height: AppSpacing.large),
              _SectionCard(section: section),
            ],
          ],
        ),
      ),
    );
  }
}

/// La scheda con lo stato della connessione: il tocco apre la schermata di
/// connessione.
class _ConnectionCard extends StatelessWidget {
  const _ConnectionCard({required this.state});

  final ConnectionViewState state;

  @override
  Widget build(BuildContext context) {
    final status = state.status;
    final battery = state.batteryLevel;
    final icon = switch (status) {
      Disconnected() || ConnectionFailed() => Icons.bluetooth_disabled,
      Connecting() => Icons.bluetooth_searching,
      Connected() => Icons.bluetooth_connected,
    };
    final title = switch (status) {
      Disconnected() => AppStrings.connectionDisconnected,
      Connecting(:final cube) => AppStrings.connectionConnecting(cube.name),
      Connected(:final cube) => AppStrings.connectionConnected(cube.name),
      ConnectionFailed(:final cube) => AppStrings.connectionFailed(cube.name),
    };
    final batteryText = battery == null
        ? null
        : AppStrings.connectionBattery(battery);
    final String? subtitle = switch (status) {
      Disconnected() || ConnectionFailed() => AppStrings.connectionOpen,
      Connecting() => null,
      Connected() => batteryText,
    };
    return Card(
      child: ListTile(
        leading: Icon(icon),
        title: Text(title),
        subtitle: subtitle == null ? null : Text(subtitle),
        trailing: const Icon(Icons.chevron_right),
        onTap: () => ConnectionScreen.open(context),
      ),
    );
  }
}

/// La scheda di una sezione: accesa se la sezione è disponibile, spenta e con
/// la scritta "In arrivo" se no.
class _SectionCard extends StatelessWidget {
  const _SectionCard({required this.section});

  final AppSection section;

  @override
  Widget build(BuildContext context) {
    final builder = section.builder;
    return Card(
      child: ListTile(
        enabled: section.isAvailable,
        leading: Icon(section.icon),
        title: Text(section.title),
        subtitle: Text(section.description),
        trailing: section.isAvailable
            ? const Icon(Icons.chevron_right)
            : const Text(AppStrings.homeSoon),
        onTap: builder == null ? null : () => _open(context, builder),
      ),
    );
  }

  void _open(BuildContext context, WidgetBuilder builder) {
    Navigator.of(context).push(MaterialPageRoute<void>(builder: builder));
  }
}
