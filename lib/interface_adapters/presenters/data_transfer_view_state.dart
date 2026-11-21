import 'package:blindsolveit/entities/data_category.dart';
import 'package:blindsolveit/use_cases/data_transfer_service.dart';

/// Com'è finita l'ultima esportazione o importazione.
enum DataTransferNoticeKind {
  /// Il file di esportazione è pronto ed è stato dato all'utente.
  exported,

  /// Non c'è niente da esportare per la categoria.
  nothingToExport,

  /// L'esportazione non è riuscita.
  exportFailed,

  /// L'importazione è riuscita.
  imported,

  /// Il file scelto non è valido per la categoria. Nessun dato è cambiato.
  invalidFile,

  /// Il file scelto non si è potuto leggere. Nessun dato è cambiato.
  unreadableFile,

  /// La scrittura dei dati importati non è riuscita. Nessun dato è cambiato.
  importFailed;

  /// Vero se l'operazione non è riuscita: l'esito si mostra come errore.
  /// "Niente da esportare" non lo è: non c'è stato nessun errore.
  bool get isFailure => switch (this) {
    exportFailed || invalidFile || unreadableFile || importFailed => true,
    exported || nothingToExport || imported => false,
  };
}

/// L'esito dell'ultima esportazione o importazione, da dire all'utente.
final class DataTransferNotice {
  const DataTransferNotice(
    this.kind,
    this.category, {
    this.summary,
    this.detail,
  });

  final DataTransferNoticeKind kind;

  /// La categoria su cui l'utente ha lavorato.
  final DataCategory category;

  /// Com'è andata l'importazione: c'è solo con
  /// [DataTransferNoticeKind.imported].
  final ImportSummary? summary;

  /// Un dettaglio per l'utente: il motivo per cui il file non è valido
  /// ([DataTransferNoticeKind.invalidFile]).
  final String? detail;

  @override
  bool operator ==(Object other) =>
      other is DataTransferNotice &&
      other.kind == kind &&
      other.category == category &&
      other.summary == summary &&
      other.detail == detail;

  @override
  int get hashCode => Object.hash(kind, category, summary, detail);

  @override
  String toString() => 'DataTransferNotice(${kind.name}, ${category.key})';
}

/// Tutto ciò che la sezione dei dati mostra: se un'operazione è in corso e
/// l'esito dell'ultima finita.
final class DataTransferViewState {
  const DataTransferViewState({this.busy = false, this.notice});

  /// Vero mentre un'esportazione o un'importazione è in corso: i pulsanti si
  /// spengono.
  final bool busy;

  /// L'esito dell'ultima operazione finita, o `null` se non ce n'è (nessuna
  /// operazione fatta, o una annullata dall'utente).
  final DataTransferNotice? notice;

  @override
  bool operator ==(Object other) =>
      other is DataTransferViewState &&
      other.busy == busy &&
      other.notice == notice;

  @override
  int get hashCode => Object.hash(busy, notice);

  @override
  String toString() => 'DataTransferViewState(busy: $busy, $notice)';
}
