import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:blindsolveit/frameworks_drivers/app/cube_providers.dart';
import 'package:blindsolveit/frameworks_drivers/ui/app_strings.dart';
import 'package:blindsolveit/frameworks_drivers/ui/app_theme.dart';
import 'package:blindsolveit/frameworks_drivers/ui/flat_net_view.dart';
import 'package:blindsolveit/frameworks_drivers/ui/screen_body.dart';
import 'package:blindsolveit/interface_adapters/presenters/connection_presenter.dart';
import 'package:blindsolveit/interface_adapters/presenters/connection_view_state.dart';
import 'package:blindsolveit/use_cases/connection_status.dart';
import 'package:blindsolveit/use_cases/interfaces/i_cube_connection.dart';

/// La schermata di connessione al cubo: ricerca, scelta del cubo, verifica
/// dello stato e sviluppo piatto.
///
/// Non decide niente: mostra l'ultimo stato del [ConnectionPresenter] e gli
/// passa i tocchi dell'utente. Uscendo dalla schermata la ricerca si ferma; la
/// connessione resta, perché serve al resto dell'app.
class ConnectionScreen extends ConsumerStatefulWidget {
  const ConnectionScreen({super.key});

  /// Apre la schermata di connessione sopra quella corrente. Torna quando
  /// l'utente la chiude.
  static Future<void> open(BuildContext context) {
    final route = MaterialPageRoute<void>(
      builder: (_) => const ConnectionScreen(),
    );
    return Navigator.of(context).push(route);
  }

  @override
  ConsumerState<ConnectionScreen> createState() => _ConnectionScreenState();
}

class _ConnectionScreenState extends ConsumerState<ConnectionScreen> {
  late final ConnectionPresenter _presenter;

  @override
  void initState() {
    super.initState();
    _presenter = ref.read(connectionPresenterProvider);
  }

  @override
  void dispose() {
    unawaited(_presenter.stopSearch());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text(AppStrings.connectionTitle)),
      body: ScreenBody(
        child: StreamBuilder<ConnectionViewState>(
          stream: _presenter.changes,
          initialData: _presenter.state,
          builder: (context, snapshot) {
            return _ConnectionBody(
              presenter: _presenter,
              state: snapshot.requireData,
            );
          },
        ),
      ),
    );
  }
}

class _ConnectionBody extends StatelessWidget {
  const _ConnectionBody({required this.presenter, required this.state});

  final ConnectionPresenter presenter;
  final ConnectionViewState state;

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(AppSpacing.medium),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: switch (state.status) {
          Disconnected() => [
            const Text(AppStrings.connectionDisconnected),
            const SizedBox(height: AppSpacing.medium),
            ..._searchSection(AppStrings.connectionStart),
          ],
          Connecting(:final cube) => [
            Text(AppStrings.connectionConnecting(cube.name)),
            const SizedBox(height: AppSpacing.medium),
            const Center(child: CircularProgressIndicator()),
          ],
          Connected(:final cube) => _connected(cube),
          ConnectionFailed(:final cube) => [
            Text(AppStrings.connectionFailed(cube.name)),
            const SizedBox(height: AppSpacing.small),
            const Text(AppStrings.connectionFailedAdvice),
            const SizedBox(height: AppSpacing.medium),
            ..._searchSection(AppStrings.connectionSearchAgain),
          ],
        },
      ),
    );
  }

  /// L'avviso di una ricerca fallita, poi il pulsante che la avvia con
  /// [startLabel] oppure, a ricerca in corso, istruzioni ed elenco dei cubi.
  List<Widget> _searchSection(String startLabel) {
    return [
      if (state.searchFailed) ...[
        const Text(AppStrings.connectionSearchFailed),
        const SizedBox(height: AppSpacing.medium),
      ],
      if (!state.isSearching)
        FilledButton(onPressed: presenter.startSearch, child: Text(startLabel))
      else ...[
        const Text(AppStrings.connectionInstructions),
        const SizedBox(height: AppSpacing.medium),
        const Row(
          children: [
            SizedBox(
              width: 20,
              height: 20,
              child: CircularProgressIndicator(strokeWidth: 2),
            ),
            SizedBox(width: 12),
            Text(AppStrings.connectionSearching),
          ],
        ),
        if (state.foundCubes.isEmpty)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: AppSpacing.small),
            child: Text(AppStrings.connectionNoCubes),
          ),
        for (final cube in state.foundCubes)
          ListTile(
            title: Text(cube.name),
            onTap: () => unawaited(presenter.connect(cube)),
          ),
        const SizedBox(height: AppSpacing.small),
        OutlinedButton(
          onPressed: () => unawaited(presenter.stopSearch()),
          child: const Text(AppStrings.connectionStopSearch),
        ),
      ],
    ];
  }

  List<Widget> _connected(FoundCube cube) {
    final battery = state.batteryLevel;
    return [
      Text(AppStrings.connectionConnected(cube.name)),
      if (battery != null) Text(AppStrings.connectionBattery(battery)),
      const SizedBox(height: AppSpacing.medium),
      ..._stateCheck(),
      const SizedBox(height: AppSpacing.medium),
      OutlinedButton(
        onPressed: () => unawaited(presenter.disconnect()),
        child: const Text(AppStrings.connectionDisconnect),
      ),
    ];
  }

  /// La domanda del momento sullo stato del cubo; a verifica finita, lo stato
  /// noto con il pulsante "Cubo risolto".
  List<Widget> _stateCheck() {
    final proposed = state.proposedNet;
    final known = state.knownNet;
    return switch (state.step) {
      StateCheckStep.requesting => [
        const Text(AppStrings.connectionRequestingState),
        const SizedBox(height: AppSpacing.medium),
        const Center(child: CircularProgressIndicator()),
      ],
      StateCheckStep.askingMatch => [
        const Text(AppStrings.connectionAskMatch),
        const SizedBox(height: AppSpacing.small),
        if (proposed != null) Center(child: FlatNetView(net: proposed)),
        const SizedBox(height: AppSpacing.medium),
        _Answers(
          yesLabel: AppStrings.connectionMatchYes,
          onYes: () => presenter.answerStateMatches(matches: true),
          noLabel: AppStrings.connectionMatchNo,
          onNo: () => presenter.answerStateMatches(matches: false),
        ),
      ],
      StateCheckStep.askingSolved => [
        const Text(AppStrings.connectionAskSolved),
        const SizedBox(height: AppSpacing.medium),
        _Answers(
          yesLabel: AppStrings.connectionSolvedYes,
          onYes: () => presenter.answerCubeSolved(solved: true),
          noLabel: AppStrings.connectionSolvedNo,
          onNo: () => presenter.answerCubeSolved(solved: false),
        ),
      ],
      StateCheckStep.failed => [
        const Text(AppStrings.connectionStateFailed),
        const SizedBox(height: AppSpacing.medium),
        FilledButton(
          onPressed: presenter.retryStateRequest,
          child: const Text(AppStrings.connectionRetry),
        ),
      ],
      StateCheckStep.none => [
        Text(
          known == null
              ? AppStrings.connectionUnknownState
              : AppStrings.connectionKnownState,
        ),
        if (known != null) ...[
          const SizedBox(height: AppSpacing.small),
          Center(child: FlatNetView(net: known)),
        ],
        const SizedBox(height: AppSpacing.medium),
        FilledButton(
          onPressed: presenter.confirmSolved,
          child: const Text(AppStrings.connectionSolved),
        ),
      ],
    };
  }
}

/// Due pulsanti affiancati per rispondere sì o no a una domanda.
class _Answers extends StatelessWidget {
  const _Answers({
    required this.yesLabel,
    required this.onYes,
    required this.noLabel,
    required this.onNo,
  });

  final String yesLabel;
  final VoidCallback onYes;
  final String noLabel;
  final VoidCallback onNo;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: FilledButton(onPressed: onYes, child: Text(yesLabel)),
        ),
        const SizedBox(width: AppSpacing.small),
        Expanded(
          child: OutlinedButton(onPressed: onNo, child: Text(noLabel)),
        ),
      ],
    );
  }
}
