import 'package:flutter/material.dart';

import 'package:blindsolveit/frameworks_drivers/ui/app_strings.dart';
import 'package:blindsolveit/frameworks_drivers/ui/app_theme.dart';
import 'package:blindsolveit/frameworks_drivers/ui/notation_input_state.dart';

/// L'inserimento della notazione, uno solo per tutta l'app: il testo scritto
/// finora e, sotto, i tasti con le sole mosse valide, al posto della tastiera
/// del telefono.
///
/// Mostra e comanda un [NotationInputState], che sta a chi usa il widget: la
/// riscrittura della trascrizione lo crea, lo legge e lo elimina, e le sezioni
/// dei setup moves e degli algoritmi faranno lo stesso. Il testo non è un
/// campo di testo, quindi la tastiera del telefono non compare mai e non ci
/// sono correzioni automatiche né apostrofi tipografici. I tasti non validi
/// sono spenti ([NotationInputState.canPress]), e lo spazio tra due mosse si
/// aggiunge da solo. Sotto i tasti ci sono la cancellazione dell'ultimo
/// carattere e quella di tutto il testo.
///
/// I tasti e i due comandi di cancellazione vanno a capo su uno schermo
/// stretto, anche con scritte lunghe. Non ha logica del dominio: non sa che
/// cosa il testo significhi.
class NotationInput extends StatelessWidget {
  const NotationInput({
    required this.state,
    this.label = AppStrings.notationLabel,
    super.key,
  });

  /// Le mosse scritte finora e i tasti attivi.
  final NotationInputState state;

  /// L'etichetta del testo.
  final String label;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: state,
      builder: (context, child) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          InputDecorator(
            decoration: InputDecoration(
              labelText: label,
              border: const OutlineInputBorder(),
            ),
            isEmpty: state.isEmpty,
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 24),
              child: Text(state.text, key: const ValueKey('notation-text')),
            ),
          ),
          const SizedBox(height: AppSpacing.small),
          Wrap(
            alignment: WrapAlignment.center,
            spacing: AppSpacing.small,
            runSpacing: AppSpacing.small,
            children: [
              for (final key in NotationKey.values)
                _KeyButton(notationKey: key, state: state),
            ],
          ),
          const SizedBox(height: AppSpacing.small),
          Wrap(
            alignment: WrapAlignment.center,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: AppSpacing.small,
            children: [
              IconButton(
                key: const ValueKey('notation-backspace'),
                icon: const Icon(Icons.backspace_outlined),
                tooltip: AppStrings.notationBackspace,
                onPressed: state.isEmpty ? null : state.backspace,
              ),
              TextButton(
                key: const ValueKey('notation-clear'),
                onPressed: state.isEmpty ? null : state.clear,
                child: const Text(AppStrings.notationClear),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Un tasto: spento se [NotationInputState.canPress] dice che la mossa
/// sarebbe sbagliata. La w, l'apostrofo, il 2 e il 3 hanno una descrizione
/// (tooltip e lettura dello schermo), perché la sola scritta dice poco a chi
/// non conosce la notazione.
class _KeyButton extends StatelessWidget {
  const _KeyButton({required this.notationKey, required this.state});

  final NotationKey notationKey;
  final NotationInputState state;

  @override
  Widget build(BuildContext context) {
    final button = FilledButton.tonal(
      key: ValueKey('notation-key-${notationKey.name}'),
      style: FilledButton.styleFrom(
        minimumSize: const Size(48, 48),
        padding: EdgeInsets.zero,
      ),
      onPressed: state.canPress(notationKey)
          ? () => state.press(notationKey)
          : null,
      child: Text(notationKey.label),
    );
    final description = _descriptionOf(notationKey);
    if (description == null) {
      return button;
    }
    return Tooltip(message: description, child: button);
  }

  static String? _descriptionOf(NotationKey key) => switch (key) {
    NotationKey.wide => AppStrings.notationKeyWide,
    NotationKey.prime => AppStrings.notationKeyPrime,
    NotationKey.twice => AppStrings.notationKeyTwice,
    NotationKey.thrice => AppStrings.notationKeyThrice,
    _ => null,
  };
}
