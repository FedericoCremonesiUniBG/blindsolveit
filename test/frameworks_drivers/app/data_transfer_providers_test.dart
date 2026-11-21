import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:blindsolveit/entities/data_category.dart';
import 'package:blindsolveit/entities/letter_pair.dart';
import 'package:blindsolveit/entities/move.dart';
import 'package:blindsolveit/entities/orientation.dart';
import 'package:blindsolveit/entities/word_associations.dart';
import 'package:blindsolveit/frameworks_drivers/app/attempt_providers.dart';
import 'package:blindsolveit/frameworks_drivers/app/data_transfer_providers.dart';
import 'package:blindsolveit/frameworks_drivers/app/user_data_providers.dart';
import 'package:blindsolveit/frameworks_drivers/database/json_data_file_codec.dart';
import 'package:blindsolveit/frameworks_drivers/device/platform_file_transfer.dart';
import 'package:blindsolveit/interface_adapters/presenters/data_transfer_view_state.dart';
import 'package:blindsolveit/use_cases/interfaces/i_user_data_repository.dart';

import '../../fixtures/fake_file_transfer.dart';
import '../../fixtures/fake_user_data_repository.dart';
import '../../fixtures/stream_helpers.dart';

void main() {
  late FakeUserDataRepository repository;
  late FakeFileTransfer files;

  setUp(() {
    repository = FakeUserDataRepository();
    files = FakeFileTransfer();
  });

  /// Un contenitore con il deposito e il passaggio dei file finti. Un provider
  /// che fallisce non si riprova da solo: la prova guarda lo stato di errore,
  /// senza timer in attesa.
  ProviderContainer newContainer([
    Future<IUserDataRepository> Function()? openRepository,
  ]) {
    final Future<IUserDataRepository> Function() open =
        openRepository ?? () async => repository;
    return ProviderContainer.test(
      retry: (_, _) => null,
      overrides: [
        userDataRepositoryProvider.overrideWith((ref) => open()),
        fileTransferProvider.overrideWithValue(files),
      ],
    );
  }

  group('formato e passaggio dei file', () {
    test('il formato di default è il JSON', () {
      final container = ProviderContainer.test();

      expect(container.read(dataFileCodecProvider), isA<JsonDataFileCodec>());
    });

    test('il passaggio dei file di default è quello del telefono', () {
      final container = ProviderContainer.test();

      expect(container.read(fileTransferProvider), isA<PlatformFileTransfer>());
    });

    test('i test possono sostituire il passaggio dei file', () {
      final container = newContainer();

      expect(container.read(fileTransferProvider), same(files));
    });
  });

  group('dataTransferServiceProvider', () {
    test('è in caricamento finché il database non risponde', () async {
      final container = newContainer();
      container.listen(dataTransferServiceProvider, (previous, next) {});

      expect(container.read(dataTransferServiceProvider).isLoading, isTrue);

      await container.read(dataTransferServiceProvider.future);

      expect(container.read(dataTransferServiceProvider).hasValue, isTrue);
    });

    test('lavora sul deposito dei dati', () async {
      repository.wordAssociations = WordAssociations({
        LetterPair('W', 'F'): 'Wi-Fi',
      });
      final container = newContainer();
      container.listen(dataTransferServiceProvider, (previous, next) {});
      final service = await container.read(dataTransferServiceProvider.future);

      final file = await service.export(DataCategory.associations);

      expect(file, isNotNull);
      expect(repository.wordAssociationsLoadCalls, 1);
    });

    test('se il database non si apre è in errore', () async {
      final container = newContainer(
        () async => throw StateError('database non disponibile'),
      );
      container.listen(dataTransferServiceProvider, (previous, next) {});

      await expectLater(
        container.read(dataTransferServiceProvider.future),
        throwsA(isA<StateError>()),
      );
      expect(container.read(dataTransferServiceProvider).hasError, isTrue);
    });
  });

  group('dataTransferPresenterProvider', () {
    test('dà un presenter con lo stato iniziale', () async {
      final container = newContainer();
      container.listen(dataTransferPresenterProvider, (previous, next) {});

      final presenter = await container.read(
        dataTransferPresenterProvider.future,
      );

      expect(presenter.state, const DataTransferViewState());
    });

    test('esporta con il passaggio dei file del contenitore', () async {
      final container = newContainer();
      container.listen(dataTransferPresenterProvider, (previous, next) {});
      final presenter = await container.read(
        dataTransferPresenterProvider.future,
      );

      await presenter.export(DataCategory.preferences);

      expect(files.savedFiles, hasLength(1));
      expect(files.savedFiles.single.fileName, startsWith('blindsolveit_'));
      expect(presenter.state.notice?.kind, DataTransferNoticeKind.exported);
    });

    test("esporta l'orientazione che l'app usa adesso", () async {
      final container = newContainer();
      container.listen(dataTransferPresenterProvider, (previous, next) {});
      container
          .read(orientationPreferenceProvider)
          .choose(
            Orientation.fromTopAndFront(top: Face.down, front: Face.front),
          );
      final presenter = await container.read(
        dataTransferPresenterProvider.future,
      );

      await presenter.export(DataCategory.preferences);

      expect(files.savedFiles.single.content, contains('"orientation": "D-F"'));
    });

    test("esportare e importare riporta l'orientazione dell'app", () async {
      final container = newContainer();
      container.listen(dataTransferPresenterProvider, (previous, next) {});
      final orientation = container.read(orientationPreferenceProvider);
      final yellowTop = Orientation.fromTopAndFront(
        top: Face.down,
        front: Face.front,
      );
      final presenter = await container.read(
        dataTransferPresenterProvider.future,
      );
      orientation.choose(yellowTop);
      await presenter.export(DataCategory.preferences);
      orientation.choose(Orientation.standard);
      files.pickResult = files.savedFiles.single.content;

      await presenter.import(
        DataCategory.preferences,
        confirm: (_) async => true,
      );

      expect(presenter.state.notice?.kind, DataTransferNoticeKind.imported);
      expect(orientation.current, yellowTop);
      expect(repository.preferences?.orientation, yellowTop);
    });

    test('un file non valido non cambia niente', () async {
      final container = newContainer();
      container.listen(dataTransferPresenterProvider, (previous, next) {});
      final presenter = await container.read(
        dataTransferPresenterProvider.future,
      );
      files.pickResult = 'non sono json';

      await presenter.import(
        DataCategory.preferences,
        confirm: (_) async => true,
      );

      expect(presenter.state.notice?.kind, DataTransferNoticeKind.invalidFile);
      expect(repository.preferencesSaveCalls, 0);
    });

    test('chiude il presenter quando il contenitore finisce', () async {
      final container = newContainer();
      container.listen(dataTransferPresenterProvider, (previous, next) {});
      final presenter = await container.read(
        dataTransferPresenterProvider.future,
      );
      var done = false;
      presenter.changes.listen((_) {}, onDone: () => done = true);

      container.dispose();
      await settle();

      expect(done, isTrue);
    });

    test('se il database non si apre è in errore', () async {
      final container = newContainer(
        () async => throw StateError('database non disponibile'),
      );
      container.listen(dataTransferPresenterProvider, (previous, next) {});

      await expectLater(
        container.read(dataTransferPresenterProvider.future),
        throwsA(isA<StateError>()),
      );
    });
  });
}
