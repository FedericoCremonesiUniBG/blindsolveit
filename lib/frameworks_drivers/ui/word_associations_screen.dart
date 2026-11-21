import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:blindsolveit/entities/letter_pair.dart';
import 'package:blindsolveit/entities/word_associations.dart';
import 'package:blindsolveit/frameworks_drivers/app/word_association_providers.dart';
import 'package:blindsolveit/frameworks_drivers/ui/app_strings.dart';
import 'package:blindsolveit/frameworks_drivers/ui/app_theme.dart';
import 'package:blindsolveit/frameworks_drivers/ui/screen_body.dart';
import 'package:blindsolveit/frameworks_drivers/ui/word_association_exercise_choice_screen.dart';
import 'package:blindsolveit/frameworks_drivers/ui/word_associations_table_screen.dart';
import 'package:blindsolveit/interface_adapters/presenters/word_associations_presenter.dart';
import 'package:blindsolveit/interface_adapters/presenters/word_associations_view_state.dart';

/// La chiave del conteggio delle coppie compilate.
const associationsCountKey = ValueKey('associations-count');

/// La chiave del pulsante che apre la tabella.
const associationsTableOpenKey = ValueKey('associations-table-open');

/// La chiave del blocco dell'esercizio, in fondo alla sezione.
const associationsExerciseSectionKey = ValueKey(
  'associations-exercise-section',
);

/// La chiave del pulsante che apre la scelta dell'esercizio.
const associationsExerciseOpenKey = ValueKey('associations-exercise-open');

/// La chiave del pulsante che annulla la scelta delle lettere.
const associationsDeselectKey = ValueKey('associations-deselect');

/// La chiave della coppia scelta, scritta in grande sopra la parola.
const associationPairKey = ValueKey('association-pair');

/// La chiave del campo della parola.
const associationWordKey = ValueKey('association-word');

/// La chiave del pulsante che salva la parola.
const associationSaveKey = ValueKey('association-save');

/// La chiave del pulsante per riprovare a leggere le associazioni.
const associationsRetryKey = ValueKey('associations-retry');

/// La chiave del pulsante di una faccia di lettere; [position] è 0 per la
/// prima lettera e 1 per la seconda.
ValueKey<String> associationFaceKey(int position, LetterFace face) =>
    ValueKey('association-face-$position-${face.name}');

/// La chiave del pulsante di una lettera; [position] è 0 per la prima
/// lettera e 1 per la seconda.
ValueKey<String> associationLetterKey(int position, String letter) =>
    ValueKey('association-letter-$position-$letter');

/// La sezione delle associazioni tra coppie di lettere e parole.
///
/// La coppia si sceglie in quattro passi, perché le 24 lettere in un solo
/// elenco sono troppe: la faccia della prima lettera, una delle sue quattro
/// lettere, la faccia della seconda e una delle sue quattro. Scelta la coppia
/// compare il campo della parola con il pulsante "Salvare" (con il campo
/// vuoto l'associazione si cancella) e una scritta dice come è andato il
/// salvataggio. Il pulsante "Tabella" apre la tabella di tutte le coppie, in
/// cui si vede che cosa manca (in rosso) e dove si sceglie la coppia con un
/// tocco. In alto il conteggio delle coppie compilate.
///
/// L'esercizio è un'altra cosa rispetto alla tabella e alla scelta della
/// coppia, che servono a vedere e a modificare le parole: sta in fondo, in un
/// blocco a parte separato da una linea, con il pulsante "Esercitarsi" che
/// apre la scelta del verso.
///
/// Toccare di nuovo un bottone scelto (faccia o lettera) annulla la scelta.
/// Scelta una lettera, le facce della stessa riga si spengono finché la
/// lettera non è annullata. "Deselezionare le lettere" annulla tutta la scelta
/// (facce e lettere, di tutte e due le lettere): serve per tornare indietro
/// dopo aver salvato una parola.
///
/// Non ci sono associazioni predefinite: parte tutto vuoto. Come tutte le
/// sezioni si apre sopra la schermata iniziale, senza barra in basso né
/// collegamenti ad altre sezioni o alla schermata di connessione, e non usa il
/// cubo.
class WordAssociationsScreen extends ConsumerWidget {
  const WordAssociationsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final loading = ref.watch(wordAssociationsPresenterProvider);
    return Scaffold(
      appBar: AppBar(title: const Text(AppStrings.sectionAssociations)),
      body: ScreenBody(
        child: loading.when(
          data: (presenter) => _Associations(presenter: presenter),
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (error, stackTrace) => Center(
            child: Padding(
              padding: const EdgeInsets.all(AppSpacing.medium),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Text(
                    AppStrings.associationsUnavailable,
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: AppSpacing.medium),
                  FilledButton(
                    key: associationsRetryKey,
                    onPressed: () =>
                        ref.invalidate(wordAssociationManagerProvider),
                    child: const Text(AppStrings.associationsRetry),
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

/// La sezione con le associazioni già lette: il conteggio, la scelta della
/// coppia e, scelta la coppia, il campo della parola.
class _Associations extends StatelessWidget {
  const _Associations({required this.presenter});

  final WordAssociationsPresenter presenter;

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<WordAssociationsViewState>(
      stream: presenter.changes,
      initialData: presenter.state,
      builder: (context, snapshot) {
        final state = snapshot.requireData;
        final pair = state.pair;
        return SingleChildScrollView(
          padding: const EdgeInsets.all(AppSpacing.medium),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                AppStrings.associationsCount(
                  state.filledCount,
                  LetterPair.count,
                ),
                key: associationsCountKey,
              ),
              const SizedBox(height: AppSpacing.small),
              Align(
                alignment: Alignment.centerLeft,
                child: OutlinedButton(
                  key: associationsTableOpenKey,
                  onPressed: () => _openTable(context),
                  child: const Text(AppStrings.associationsTable),
                ),
              ),
              const SizedBox(height: AppSpacing.medium),
              _LetterPicker(
                title: AppStrings.associationsFirst,
                position: 0,
                face: state.firstFace,
                letter: state.firstLetter,
                onFace: presenter.selectFirstFace,
                onLetter: presenter.selectFirstLetter,
              ),
              const SizedBox(height: AppSpacing.medium),
              _LetterPicker(
                title: AppStrings.associationsSecond,
                position: 1,
                face: state.secondFace,
                letter: state.secondLetter,
                onFace: presenter.selectSecondFace,
                onLetter: presenter.selectSecondLetter,
              ),
              const SizedBox(height: AppSpacing.small),
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton(
                  key: associationsDeselectKey,
                  onPressed: state.hasSelection
                      ? presenter.clearSelection
                      : null,
                  child: const Text(AppStrings.associationsDeselect),
                ),
              ),
              if (pair != null) ...[
                const SizedBox(height: AppSpacing.large),
                _WordEditor(
                  key: ValueKey('association-editor-$pair'),
                  pair: pair,
                  initialWord: state.word,
                  presenter: presenter,
                ),
              ],
              const SizedBox(height: AppSpacing.large),
              const Divider(),
              const SizedBox(height: AppSpacing.medium),
              _ExerciseBlock(onOpen: () => _openExercise(context)),
            ],
          ),
        );
      },
    );
  }

  /// Apre la scelta del verso dell'esercizio, sopra la sezione.
  void _openExercise(BuildContext context) {
    Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (_) => const WordAssociationExerciseChoiceScreen(),
      ),
    );
  }

  /// Apre la tabella con le associazioni di adesso e, se l'utente tocca una
  /// cella, sceglie quella coppia.
  Future<void> _openTable(BuildContext context) async {
    final pair = await Navigator.of(context).push<LetterPair>(
      MaterialPageRoute(
        builder: (_) =>
            WordAssociationsTableScreen(associations: presenter.associations),
      ),
    );
    if (pair != null) {
      presenter.selectPair(pair);
    }
  }
}

/// Il blocco dell'esercizio, in fondo alla sezione e separato dal resto: un
/// titolo, una riga che dice a che cosa serve e il pulsante che apre la scelta
/// del verso.
class _ExerciseBlock extends StatelessWidget {
  const _ExerciseBlock({required this.onOpen});

  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    return Column(
      key: associationsExerciseSectionKey,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          AppStrings.associationsExerciseSection,
          style: Theme.of(context).textTheme.titleMedium,
        ),
        const SizedBox(height: AppSpacing.small),
        const Text(AppStrings.associationsExerciseSectionHint),
        const SizedBox(height: AppSpacing.medium),
        FilledButton.tonal(
          key: associationsExerciseOpenKey,
          onPressed: onOpen,
          child: const Text(AppStrings.associationsExerciseOpen),
        ),
      ],
    );
  }
}

/// Il titolo di una lettera con la scelta in due passi: le sei facce e, scelta
/// la faccia, le sue quattro lettere. Un bottone scelto si annulla toccandolo
/// di nuovo; scelta la lettera le facce sono spente. I bottoni non hanno la
/// spunta, che li allargherebbe: la scelta si vede dal colore.
class _LetterPicker extends StatelessWidget {
  const _LetterPicker({
    required this.title,
    required this.position,
    required this.face,
    required this.letter,
    required this.onFace,
    required this.onLetter,
  });

  final String title;
  final int position;
  final LetterFace? face;
  final String? letter;
  final ValueChanged<LetterFace> onFace;
  final ValueChanged<String> onLetter;

  @override
  Widget build(BuildContext context) {
    final chosenFace = face;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(title, style: Theme.of(context).textTheme.titleMedium),
        const SizedBox(height: AppSpacing.small),
        Wrap(
          spacing: AppSpacing.small,
          runSpacing: AppSpacing.small,
          children: [
            for (final option in LetterFace.values)
              ChoiceChip(
                key: associationFaceKey(position, option),
                label: Text(AppStrings.associationsFaceLabel(option)),
                showCheckmark: false,
                selected: option == chosenFace,
                // Scelta la lettera, le facce si spengono: prima si annulla
                // la lettera.
                onSelected: letter == null ? (_) => onFace(option) : null,
              ),
          ],
        ),
        if (chosenFace != null) ...[
          const SizedBox(height: AppSpacing.small),
          Wrap(
            spacing: AppSpacing.small,
            runSpacing: AppSpacing.small,
            children: [
              for (final option in chosenFace.letters)
                ChoiceChip(
                  key: associationLetterKey(position, option),
                  label: Text(option),
                  showCheckmark: false,
                  selected: option == letter,
                  onSelected: (_) => onLetter(option),
                ),
            ],
          ),
        ],
      ],
    );
  }
}

/// La coppia scelta, il campo della sua parola e il pulsante che la salva.
/// Ogni coppia ha il suo campo, che parte dalla parola salvata.
class _WordEditor extends StatefulWidget {
  const _WordEditor({
    required this.pair,
    required this.initialWord,
    required this.presenter,
    super.key,
  });

  final LetterPair pair;
  final String initialWord;
  final WordAssociationsPresenter presenter;

  @override
  State<_WordEditor> createState() => _WordEditorState();
}

class _WordEditorState extends State<_WordEditor> {
  late final TextEditingController _controller;

  /// Vero dal tocco su "Salvare" alla fine del salvataggio: evita un secondo
  /// salvataggio mentre il primo è in corso.
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: widget.initialWord);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  /// Salva la parola del campo e dice com'è andata. Se la parola è stata
  /// scritta o cancellata, il campo mostra quella salvata (senza gli spazi in
  /// più).
  Future<void> _save() async {
    if (_saving) {
      return;
    }
    final messenger = ScaffoldMessenger.of(context);
    setState(() => _saving = true);
    final result = await widget.presenter.save(_controller.text);
    if (!mounted) {
      return;
    }
    setState(() => _saving = false);
    if (result == null) {
      return;
    }
    _controller.text = widget.presenter.state.word;
    messenger.showSnackBar(
      SnackBar(content: Text(AppStrings.associationsSaveResult(result))),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          AppStrings.associationsPair(widget.pair),
          key: associationPairKey,
          style: Theme.of(context).textTheme.headlineMedium,
        ),
        const SizedBox(height: AppSpacing.small),
        TextField(
          key: associationWordKey,
          controller: _controller,
          maxLength: WordAssociations.maxWordLength,
          textInputAction: TextInputAction.done,
          onSubmitted: (_) => _save(),
          decoration: const InputDecoration(
            labelText: AppStrings.associationsWordLabel,
            helperText: AppStrings.associationsWordHint,
            counterText: '',
          ),
        ),
        const SizedBox(height: AppSpacing.medium),
        FilledButton(
          key: associationSaveKey,
          onPressed: _saving ? null : _save,
          child: const Text(AppStrings.associationsSave),
        ),
      ],
    );
  }
}
