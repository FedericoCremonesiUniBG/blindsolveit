import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:blindsolveit/entities/setup_moves_entry.dart';
import 'package:blindsolveit/frameworks_drivers/app/setup_moves_providers.dart';
import 'package:blindsolveit/frameworks_drivers/ui/app_strings.dart';
import 'package:blindsolveit/frameworks_drivers/ui/app_theme.dart';
import 'package:blindsolveit/frameworks_drivers/ui/notation_input.dart';
import 'package:blindsolveit/frameworks_drivers/ui/notation_input_state.dart';
import 'package:blindsolveit/frameworks_drivers/ui/screen_body.dart';
import 'package:blindsolveit/frameworks_drivers/ui/transcription_screen.dart';
import 'package:blindsolveit/interface_adapters/presenters/setup_moves_presenter.dart';

const _defaultKey = ValueKey('setup-edit-default-line');
const _useDefaultKey = ValueKey('setup-edit-use-default');
const _cubeKey = ValueKey('setup-edit-cube');
const _saveKey = ValueKey('setup-edit-save');

/// La modifica di una voce delle setup moves e degli algoritmi: la tastiera
/// della notazione parte dalle mosse in uso e le mosse si scrivono con i tasti,
/// si prendono dal predefinito o si eseguono sul cubo.
///
/// "Salvare" mette le mosse in uso e le salva sul telefono, poi chiude la
/// schermata dando l'esito all'elenco, che lo mostra. Uscire senza salvare non
/// cambia niente. Il pulsante è spento finché il testo è vuoto e la voce non
/// può esserlo (un algoritmo).
///
/// "Scrivere con il cubo" apre la schermata della trascrizione, con in più il
/// pulsante per usare il testo; le mosse trascritte sostituiscono quelle della
/// tastiera, che l'utente può ancora cambiare prima di salvare.
class SetupMovesEditScreen extends ConsumerStatefulWidget {
  const SetupMovesEditScreen({required this.entry, super.key});

  /// La voce da modificare.
  final SetupMovesEntry entry;

  @override
  ConsumerState<SetupMovesEditScreen> createState() =>
      _SetupMovesEditScreenState();
}

class _SetupMovesEditScreenState extends ConsumerState<SetupMovesEditScreen> {
  late final NotationInputState _notation;

  /// Vero dal tocco su "Salvare" alla chiusura della schermata: evita un
  /// secondo salvataggio e una seconda chiusura.
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final presenter = ref.read(setupMovesPresenterProvider);
    _notation = NotationInputState(presenter.notationOf(widget.entry) ?? '');
  }

  @override
  void dispose() {
    _notation.dispose();
    super.dispose();
  }

  /// Sostituisce le mosse della tastiera con quelle di default.
  void _useDefault(SetupMovesPresenter presenter) {
    _notation.replace(presenter.defaultNotationOf(widget.entry));
  }

  /// Apre la trascrizione e, se l'utente ne usa il testo, lo mette nella
  /// tastiera.
  Future<void> _writeWithCube() async {
    final text = await Navigator.of(context).push<String>(
      MaterialPageRoute(
        builder: (_) => const TranscriptionScreen(offerUse: true),
      ),
    );
    if (text != null && mounted) {
      _notation.replace(text);
    }
  }

  /// Salva le mosse della tastiera e chiude la schermata con l'esito.
  Future<void> _save(SetupMovesPresenter presenter) async {
    if (_saving) {
      return;
    }
    final navigator = Navigator.of(context);
    setState(() => _saving = true);
    final result = await presenter.save(widget.entry, _notation.text);
    if (mounted) {
      navigator.pop(result);
    }
  }

  @override
  Widget build(BuildContext context) {
    final presenter = ref.watch(setupMovesPresenterProvider);
    final entry = widget.entry;
    final allowsEmpty = presenter.allowsEmpty(entry);
    return Scaffold(
      appBar: AppBar(title: Text(AppStrings.setupMovesEntryLabel(entry))),
      body: ScreenBody(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(AppSpacing.medium),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text(AppStrings.setupMovesEditHint),
              const SizedBox(height: AppSpacing.medium),
              NotationInput(state: _notation),
              const SizedBox(height: AppSpacing.small),
              Text(
                AppStrings.setupMovesDefaultLine(
                  presenter.defaultNotationOf(entry),
                ),
                key: _defaultKey,
              ),
              Text(
                allowsEmpty
                    ? AppStrings.setupMovesEmptyAllowed
                    : AppStrings.setupMovesEmptyNotAllowed,
              ),
              const SizedBox(height: AppSpacing.medium),
              Wrap(
                alignment: WrapAlignment.center,
                spacing: AppSpacing.small,
                runSpacing: AppSpacing.small,
                children: [
                  OutlinedButton(
                    key: _useDefaultKey,
                    onPressed: () => _useDefault(presenter),
                    child: const Text(AppStrings.setupMovesUseDefault),
                  ),
                  OutlinedButton(
                    key: _cubeKey,
                    onPressed: _writeWithCube,
                    child: const Text(AppStrings.setupMovesWriteWithCube),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.medium),
              ListenableBuilder(
                listenable: _notation,
                builder: (context, child) => FilledButton(
                  key: _saveKey,
                  onPressed: _saving || (_notation.isEmpty && !allowsEmpty)
                      ? null
                      : () => _save(presenter),
                  child: const Text(AppStrings.setupMovesSave),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
