import 'dart:async';

import 'package:blindsolveit/entities/data_category.dart';
import 'package:blindsolveit/entities/data_package.dart';
import 'package:blindsolveit/interface_adapters/presenters/data_transfer_view_state.dart';
import 'package:blindsolveit/use_cases/data_transfer_service.dart';
import 'package:blindsolveit/use_cases/interfaces/i_file_transfer.dart';

/// Il presenter della sezione dei dati: conduce un'esportazione o
/// un'importazione dall'inizio alla fine e dice com'è andata.
///
/// Sta tra la schermata, il [DataTransferService] (le regole) e
/// l'[IFileTransfer] (il passaggio dei file con il telefono). Fa una sola
/// operazione alla volta: finché ce n'è una in corso lo stato è `busy` e i
/// comandi nuovi non fanno niente. Non lancia mai: ogni errore diventa un
/// [DataTransferNotice].
///
/// **Importare** passa per quattro punti: l'utente sceglie il file, il file si
/// legge e si controlla (un file non valido finisce qui, senza cambiare
/// niente), le categorie che sostituiscono i dati chiedono la conferma
/// dell'utente con la funzione `confirm` che dà la schermata, e solo dopo i
/// dati si scrivono. Se l'utente annulla la scelta del file o non conferma,
/// non c'è nessun esito da dire. Se la conferma stessa fallisce, i dati non
/// cambiano e l'esito è `importFailed`.
final class DataTransferPresenter {
  /// Crea il presenter sopra [_service] e [_files].
  DataTransferPresenter(this._service, this._files);

  final DataTransferService _service;
  final IFileTransfer _files;
  final StreamController<DataTransferViewState> _changes =
      StreamController<DataTransferViewState>.broadcast();

  DataTransferViewState _state = const DataTransferViewState();

  /// Ciò che la sezione mostra adesso.
  DataTransferViewState get state => _state;

  /// Ogni nuovo stato. Flusso broadcast.
  Stream<DataTransferViewState> get changes => _changes.stream;

  /// Esporta [category]: prepara il file e lo fa salvare all'utente. Se
  /// l'utente chiude la finestra del salvataggio non c'è niente da dire.
  Future<void> export(DataCategory category) async {
    if (_state.busy) {
      return;
    }
    _emit(const DataTransferViewState(busy: true));
    DataTransferNotice? notice;
    try {
      final file = await _service.export(category);
      if (file == null) {
        notice = DataTransferNotice(
          DataTransferNoticeKind.nothingToExport,
          category,
        );
      } else {
        final saved = await _files.saveTextFile(
          fileName: file.fileName,
          content: file.content,
        );
        if (saved) {
          notice = DataTransferNotice(
            DataTransferNoticeKind.exported,
            category,
          );
        }
      }
    } on Object {
      notice = DataTransferNotice(
        DataTransferNoticeKind.exportFailed,
        category,
      );
    }
    _emit(DataTransferViewState(notice: notice));
  }

  /// Importa [category]: fa scegliere un file, lo controlla e, se la categoria
  /// sostituisce i dati, chiede la conferma con [confirm], che riceve i dati
  /// letti dal file e dà `true` se l'utente conferma.
  Future<void> import(
    DataCategory category, {
    required Future<bool> Function(DataPackage package) confirm,
  }) async {
    if (_state.busy) {
      return;
    }
    _emit(const DataTransferViewState(busy: true));
    _emit(DataTransferViewState(notice: await _import(category, confirm)));
  }

  /// I passi dell'importazione; dà l'esito da dire, o `null` se non c'è niente
  /// da dire perché l'utente ha annullato.
  Future<DataTransferNotice?> _import(
    DataCategory category,
    Future<bool> Function(DataPackage package) confirm,
  ) async {
    final String? text;
    try {
      text = await _files.pickTextFile();
    } on FormatException catch (error) {
      return DataTransferNotice(
        DataTransferNoticeKind.invalidFile,
        category,
        detail: error.message,
      );
    } on Object {
      return DataTransferNotice(
        DataTransferNoticeKind.unreadableFile,
        category,
      );
    }
    if (text == null) {
      return null;
    }
    final DataPackage package;
    try {
      package = _service.parse(category, text);
    } on FormatException catch (error) {
      return DataTransferNotice(
        DataTransferNoticeKind.invalidFile,
        category,
        detail: error.message,
      );
    }
    try {
      if (category.replacesData && !await confirm(package)) {
        return null;
      }
      final summary = await _service.apply(package);
      return DataTransferNotice(
        DataTransferNoticeKind.imported,
        category,
        summary: summary,
      );
    } on Object {
      return DataTransferNotice(DataTransferNoticeKind.importFailed, category);
    }
  }

  void _emit(DataTransferViewState state) {
    _state = state;
    if (!_changes.isClosed) {
      _changes.add(state);
    }
  }

  /// Chiude [changes]. Un'operazione ancora in corso finisce senza dare altri
  /// stati.
  Future<void> dispose() => _changes.close();
}
