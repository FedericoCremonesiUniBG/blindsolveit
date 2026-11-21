import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'package:blindsolveit/entities/letter_pair.dart';
import 'package:blindsolveit/entities/letter_scheme.dart';
import 'package:blindsolveit/entities/word_associations.dart';

/// La chiave della cella di una coppia, per ritrovarla nei test.
ValueKey<String> associationCellKey(LetterPair pair) =>
    ValueKey('association-cell-$pair');

/// La chiave dell'intestazione di una riga (la prima lettera).
ValueKey<String> associationRowHeaderKey(String letter) =>
    ValueKey('association-row-$letter');

/// La chiave dell'intestazione di una colonna (la seconda lettera).
ValueKey<String> associationColumnHeaderKey(String letter) =>
    ValueKey('association-column-$letter');

/// La chiave della zona delle celle, quella che scorre nei due versi.
const associationTableBodyKey = ValueKey('association-table-body');

const double _cellWidth = 96;
const double _cellHeight = 48;
const double _headerWidth = 40;
const double _headerHeight = 40;

/// La tabella delle 576 associazioni: la prima lettera sulle righe, la
/// seconda sulle colonne, come un foglio di calcolo.
///
/// Ogni cella dice la parola della coppia, oppure è rossa se la coppia non è
/// compilata, così si vede a colpo d'occhio che cosa manca. La tabella è
/// troppo grande per stare tutta sullo schermo (24 righe per 24 colonne con
/// celle leggibili): scorre in orizzontale e in verticale, e le lettere delle
/// righe e delle colonne restano ferme ai bordi mentre le celle scorrono. Una
/// linea più spessa ogni quattro righe e quattro colonne separa le facce di
/// Speffz. Toccare una cella chiama [onSelect] con la sua coppia.
class WordAssociationsTable extends StatefulWidget {
  const WordAssociationsTable({
    required this.associations,
    required this.onSelect,
    super.key,
  });

  /// Le associazioni da mostrare.
  final WordAssociations associations;

  /// Chiamata con la coppia della cella toccata.
  final ValueChanged<LetterPair> onSelect;

  @override
  State<WordAssociationsTable> createState() => _WordAssociationsTableState();
}

class _WordAssociationsTableState extends State<WordAssociationsTable> {
  final ScrollController _bodyHorizontal = ScrollController();
  final ScrollController _bodyVertical = ScrollController();
  final ScrollController _columnHeaders = ScrollController();
  final ScrollController _rowHeaders = ScrollController();

  @override
  void initState() {
    super.initState();
    _bodyHorizontal.addListener(() => _follow(_bodyHorizontal, _columnHeaders));
    _bodyVertical.addListener(() => _follow(_bodyVertical, _rowHeaders));
  }

  @override
  void dispose() {
    _bodyHorizontal.dispose();
    _bodyVertical.dispose();
    _columnHeaders.dispose();
    _rowHeaders.dispose();
    super.dispose();
  }

  /// Porta la fila di lettere [target] dove è arrivata la zona delle celle
  /// [source], così le lettere restano allineate alle celle.
  void _follow(ScrollController source, ScrollController target) {
    if (!source.hasClients || !target.hasClients) {
      return;
    }
    final position = target.position;
    if (!position.hasContentDimensions) {
      return;
    }
    final offset = math.min(
      math.max(source.offset, position.minScrollExtent),
      position.maxScrollExtent,
    );
    if (position.pixels != offset) {
      target.jumpTo(offset);
    }
  }

  @override
  Widget build(BuildContext context) {
    final letters = LetterScheme.speffz.letters;
    final colors = Theme.of(context).colorScheme;
    return Column(
      children: [
        SizedBox(
          height: _headerHeight,
          child: Row(
            children: [
              Container(
                width: _headerWidth,
                color: colors.surfaceContainerHighest,
              ),
              Expanded(
                child: SingleChildScrollView(
                  controller: _columnHeaders,
                  scrollDirection: Axis.horizontal,
                  physics: const NeverScrollableScrollPhysics(),
                  child: Row(
                    children: [
                      for (var i = 0; i < letters.length; i++)
                        _Header(
                          key: associationColumnHeaderKey(letters[i]),
                          letter: letters[i],
                          width: _cellWidth,
                          height: _headerHeight,
                          border: _border(colors, column: i),
                        ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
        Expanded(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SizedBox(
                width: _headerWidth,
                child: SingleChildScrollView(
                  controller: _rowHeaders,
                  physics: const NeverScrollableScrollPhysics(),
                  child: Column(
                    children: [
                      for (var i = 0; i < letters.length; i++)
                        _Header(
                          key: associationRowHeaderKey(letters[i]),
                          letter: letters[i],
                          width: _headerWidth,
                          height: _cellHeight,
                          border: _border(colors, row: i),
                        ),
                    ],
                  ),
                ),
              ),
              Expanded(
                child: SingleChildScrollView(
                  key: associationTableBodyKey,
                  controller: _bodyHorizontal,
                  scrollDirection: Axis.horizontal,
                  physics: const ClampingScrollPhysics(),
                  child: SingleChildScrollView(
                    controller: _bodyVertical,
                    physics: const ClampingScrollPhysics(),
                    child: Column(
                      children: [
                        for (var row = 0; row < letters.length; row++)
                          Row(
                            children: [
                              for (
                                var column = 0;
                                column < letters.length;
                                column++
                              )
                                _cell(
                                  colors,
                                  LetterPair(letters[row], letters[column]),
                                  row,
                                  column,
                                ),
                            ],
                          ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  /// La cella della [pair] alla [row] e [column] (da 0): la sua parola, o il
  /// rosso se manca.
  Widget _cell(ColorScheme colors, LetterPair pair, int row, int column) {
    final word = widget.associations.wordOf(pair);
    return SizedBox(
      key: associationCellKey(pair),
      width: _cellWidth,
      height: _cellHeight,
      child: Material(
        color: word == null ? colors.errorContainer : colors.primaryContainer,
        child: InkWell(
          onTap: () => widget.onSelect(pair),
          child: Container(
            decoration: BoxDecoration(
              border: _border(colors, row: row, column: column),
            ),
            padding: const EdgeInsets.symmetric(horizontal: 4),
            alignment: Alignment.center,
            child: word == null
                ? null
                : Text(
                    word,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.bodySmall
                        ?.copyWith(color: colors.onPrimaryContainer),
                  ),
          ),
        ),
      ),
    );
  }

  /// Il bordo di una cella o di un'intestazione: sottile, e più spesso sul
  /// lato destro dell'ultima colonna e sul lato basso dell'ultima riga di ogni
  /// faccia. Senza [row] o senza [column] il lato corrispondente non c'è.
  static Border _border(ColorScheme colors, {int? row, int? column}) {
    BorderSide side(int index) =>
        BorderSide(color: colors.outline, width: index % 4 == 3 ? 2 : 0.5);
    return Border(
      right: column == null ? BorderSide.none : side(column),
      bottom: row == null ? BorderSide.none : side(row),
    );
  }
}

/// Una lettera di intestazione, di una riga o di una colonna.
class _Header extends StatelessWidget {
  const _Header({
    required this.letter,
    required this.width,
    required this.height,
    required this.border,
    super.key,
  });

  final String letter;
  final double width;
  final double height;
  final Border border;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Container(
      width: width,
      height: height,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: colors.surfaceContainerHighest,
        border: border,
      ),
      child: Text(letter, style: Theme.of(context).textTheme.titleSmall),
    );
  }
}
