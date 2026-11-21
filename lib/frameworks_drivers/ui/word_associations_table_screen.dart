import 'package:flutter/material.dart';

import 'package:blindsolveit/entities/letter_pair.dart';
import 'package:blindsolveit/entities/word_associations.dart';
import 'package:blindsolveit/frameworks_drivers/ui/app_strings.dart';
import 'package:blindsolveit/frameworks_drivers/ui/app_theme.dart';
import 'package:blindsolveit/frameworks_drivers/ui/word_associations_table.dart';

/// La schermata con la tabella di tutte le associazioni, per vedere a colpo
/// d'occhio quali coppie sono compilate e quali mancano (in rosso).
///
/// Si apre dalla sezione delle associazioni con le [associations] di quel
/// momento. Toccare una cella chiude la schermata dando la sua [LetterPair]:
/// la sezione la sceglie per modificarne la parola. Come le altre schermate
/// non ha collegamenti ad altre sezioni; a differenza delle altre non è
/// stretta come `ScreenBody`, perché la tabella ha bisogno di tutta la
/// larghezza.
class WordAssociationsTableScreen extends StatelessWidget {
  const WordAssociationsTableScreen({required this.associations, super.key});

  /// Le associazioni da mostrare.
  final WordAssociations associations;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text(AppStrings.associationsTableTitle)),
      body: SafeArea(
        child: Column(
          children: [
            const Padding(
              padding: EdgeInsets.all(AppSpacing.small),
              child: Text(AppStrings.associationsTableHint),
            ),
            Expanded(
              child: WordAssociationsTable(
                associations: associations,
                onSelect: (LetterPair pair) => Navigator.of(context).pop(pair),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
