import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:blindsolveit/frameworks_drivers/app/attempt_providers.dart';
import 'package:blindsolveit/frameworks_drivers/app/user_data_providers.dart';
import 'package:blindsolveit/frameworks_drivers/database/json_data_file_codec.dart';
import 'package:blindsolveit/frameworks_drivers/device/platform_file_transfer.dart';
import 'package:blindsolveit/interface_adapters/presenters/data_transfer_presenter.dart';
import 'package:blindsolveit/use_cases/data_transfer_service.dart';
import 'package:blindsolveit/use_cases/interfaces/i_data_file_codec.dart';
import 'package:blindsolveit/use_cases/interfaces/i_file_transfer.dart';

// I provider della sezione dei dati (card #76): esportazione e importazione
// per categoria. Vivono solo finché la sezione è aperta (`autoDispose`). I
// due anelli che toccano il telefono, il formato dei file e il passaggio dei
// file, sono provider a parte: i test li sostituiscono con
// `overrideWithValue`.

/// Il formato dei file di esportazione: JSON con intestazione.
final dataFileCodecProvider = Provider<IDataFileCodec>(
  (ref) => const JsonDataFileCodec(),
);

/// Il passaggio dei file con il telefono: finestra di salvataggio e selettore
/// di file. Nei test si sostituisce con un passaggio finto.
final fileTransferProvider = Provider<IFileTransfer>(
  (ref) => const PlatformFileTransfer(),
);

/// Il servizio di esportazione e importazione, sul deposito dei dati e sulle
/// preferenze in memoria. Lo stato è di caricamento finché il database non
/// risponde, e di errore se non si apre.
final dataTransferServiceProvider =
    FutureProvider.autoDispose<DataTransferService>((ref) async {
      final repository = await ref.watch(userDataRepositoryProvider.future);
      final preferences = await ref.watch(
        userPreferencesServiceProvider.future,
      );
      return DataTransferService(
        repository,
        codec: ref.watch(dataFileCodecProvider),
        preferences: preferences,
      );
    });

/// Il presenter della sezione, sopra il servizio e il passaggio dei file.
final dataTransferPresenterProvider =
    FutureProvider.autoDispose<DataTransferPresenter>((ref) async {
      final service = await ref.watch(dataTransferServiceProvider.future);
      final presenter = DataTransferPresenter(
        service,
        ref.watch(fileTransferProvider),
      );
      ref.onDispose(presenter.dispose);
      return presenter;
    });
