import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:blindsolveit/entities/data_category.dart';
import 'package:blindsolveit/entities/data_package.dart';
import 'package:blindsolveit/frameworks_drivers/app/data_transfer_providers.dart';
import 'package:blindsolveit/frameworks_drivers/app/user_data_providers.dart';
import 'package:blindsolveit/frameworks_drivers/ui/app_strings.dart';
import 'package:blindsolveit/frameworks_drivers/ui/app_theme.dart';
import 'package:blindsolveit/frameworks_drivers/ui/screen_body.dart';
import 'package:blindsolveit/interface_adapters/presenters/data_transfer_presenter.dart';
import 'package:blindsolveit/interface_adapters/presenters/data_transfer_view_state.dart';

/// La chiave della scritta con l'esito dell'ultima operazione.
const dataNoticeKey = ValueKey('data-notice');

/// La chiave della barra che compare mentre un'operazione è in corso.
const dataBusyKey = ValueKey('data-busy');

/// La chiave del pulsante per riprovare a leggere i dati.
const dataRetryKey = ValueKey('data-retry');

/// La chiave del pulsante con cui l'utente conferma la sostituzione dei dati.
const dataConfirmKey = ValueKey('data-confirm');

/// La chiave del pulsante con cui l'utente rinuncia alla sostituzione.
const dataConfirmCancelKey = ValueKey('data-confirm-cancel');

/// La chiave della scheda di una categoria.
ValueKey<String> dataCardKey(DataCategory category) =>
    ValueKey('data-card-${category.key}');

/// La chiave del pulsante che esporta una categoria.
ValueKey<String> dataExportKey(DataCategory category) =>
    ValueKey('data-export-${category.key}');

/// La chiave del pulsante che importa una categoria.
ValueKey<String> dataImportKey(DataCategory category) =>
    ValueKey('data-import-${category.key}');

/// La sezione dei dati: esportare e importare i propri dati per categoria
/// (solve, preferenze, setup moves e algoritmi, associazioni).
///
/// Una scheda per categoria, con i pulsanti "Esportare" e "Importare".
/// Esportare apre la finestra di salvataggio del telefono, dove l'utente
/// sceglie la cartella (per esempio Download) per il file della categoria.
/// Importare fa scegliere un file: se la categoria sostituisce i
/// dati attuali (tutte tranne le solve) compare prima una conferma, con le
/// scelte "Annullare" e "Sostituire". In alto una scritta dice com'è finita
/// l'ultima operazione, in rosso se non è riuscita. Mentre un'operazione è in
/// corso i pulsanti sono spenti.
///
/// Come tutte le sezioni si apre sopra la schermata iniziale, senza barra in
/// basso né collegamenti ad altre sezioni o alla schermata di connessione, e
/// non usa il cubo.
class DataScreen extends ConsumerWidget {
  const DataScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final loading = ref.watch(dataTransferPresenterProvider);
    return Scaffold(
      appBar: AppBar(title: const Text(AppStrings.sectionData)),
      body: ScreenBody(
        child: loading.when(
          data: (presenter) => _Data(presenter: presenter),
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (error, stackTrace) => Center(
            child: Padding(
              padding: const EdgeInsets.all(AppSpacing.medium),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Text(
                    AppStrings.dataUnavailable,
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: AppSpacing.medium),
                  FilledButton(
                    key: dataRetryKey,
                    // Quello che può mancare è il database: riprovare lo
                    // riapre, e da lì si rifanno servizio e presenter.
                    onPressed: () => ref.invalidate(userDataRepositoryProvider),
                    child: const Text(AppStrings.dataRetry),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// La sezione con il presenter già pronto: la spiegazione, l'esito
/// dell'ultima operazione e le schede delle categorie.
class _Data extends StatefulWidget {
  const _Data({required this.presenter});

  final DataTransferPresenter presenter;

  @override
  State<_Data> createState() => _DataState();
}

class _DataState extends State<_Data> {
  /// Chiede all'utente di confermare la sostituzione dei dati con quelli di
  /// [package]. Dà `true` se conferma; se la schermata è già chiusa, o se
  /// l'utente chiude la finestra senza scegliere, dà `false`.
  Future<bool> _confirm(DataPackage package) async {
    if (!mounted) {
      return false;
    }
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => _ConfirmDialog(package: package),
    );
    return confirmed ?? false;
  }

  @override
  Widget build(BuildContext context) {
    final presenter = widget.presenter;
    return StreamBuilder<DataTransferViewState>(
      stream: presenter.changes,
      initialData: presenter.state,
      builder: (context, snapshot) {
        final state = snapshot.requireData;
        final notice = state.notice;
        return ListView(
          padding: const EdgeInsets.all(AppSpacing.medium),
          children: [
            if (state.busy) ...[
              const LinearProgressIndicator(key: dataBusyKey),
              const SizedBox(height: AppSpacing.small),
            ],
            const Text(AppStrings.dataIntro),
            const SizedBox(height: AppSpacing.medium),
            if (notice != null) ...[
              _NoticeCard(notice: notice),
              const SizedBox(height: AppSpacing.small),
            ],
            for (final category in DataCategory.values)
              _CategoryCard(
                category: category,
                busy: state.busy,
                onExport: () => presenter.export(category),
                onImport: () => presenter.import(category, confirm: _confirm),
              ),
          ],
        );
      },
    );
  }
}

/// La scritta con l'esito dell'ultima operazione: sul colore dell'errore se
/// non è riuscita, su un colore neutro altrimenti.
class _NoticeCard extends StatelessWidget {
  const _NoticeCard({required this.notice});

  final DataTransferNotice notice;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final failure = notice.kind.isFailure;
    return Card(
      key: dataNoticeKey,
      color: failure ? colors.errorContainer : colors.secondaryContainer,
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.medium),
        child: Text(
          AppStrings.dataNotice(notice),
          style: TextStyle(
            color: failure
                ? colors.onErrorContainer
                : colors.onSecondaryContainer,
          ),
        ),
      ),
    );
  }
}

/// La scheda di una categoria: il nome, che cosa contiene e i due pulsanti.
class _CategoryCard extends StatelessWidget {
  const _CategoryCard({
    required this.category,
    required this.busy,
    required this.onExport,
    required this.onImport,
  });

  final DataCategory category;
  final bool busy;
  final VoidCallback onExport;
  final VoidCallback onImport;

  @override
  Widget build(BuildContext context) {
    return Card(
      key: dataCardKey(category),
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.medium),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              AppStrings.dataCategoryName(category),
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: AppSpacing.small),
            Text(AppStrings.dataCategoryHint(category)),
            const SizedBox(height: AppSpacing.medium),
            Wrap(
              spacing: AppSpacing.small,
              runSpacing: AppSpacing.small,
              children: [
                OutlinedButton(
                  key: dataExportKey(category),
                  onPressed: busy ? null : onExport,
                  child: const Text(AppStrings.dataExport),
                ),
                FilledButton.tonal(
                  key: dataImportKey(category),
                  onPressed: busy ? null : onImport,
                  child: const Text(AppStrings.dataImport),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// La finestra che chiede di confermare la sostituzione dei dati con quelli
/// del file.
class _ConfirmDialog extends StatelessWidget {
  const _ConfirmDialog({required this.package});

  final DataPackage package;

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(AppStrings.dataConfirmTitle(package.category)),
      content: Text(AppStrings.dataConfirmBody(package)),
      actions: [
        TextButton(
          key: dataConfirmCancelKey,
          onPressed: () => Navigator.of(context).pop(false),
          child: const Text(AppStrings.dataConfirmCancel),
        ),
        FilledButton(
          key: dataConfirmKey,
          onPressed: () => Navigator.of(context).pop(true),
          child: const Text(AppStrings.dataConfirmReplace),
        ),
      ],
    );
  }
}
