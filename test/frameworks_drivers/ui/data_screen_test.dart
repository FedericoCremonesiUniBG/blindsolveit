import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart' hide Orientation;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:blindsolveit/entities/data_category.dart';
import 'package:blindsolveit/entities/data_package.dart';
import 'package:blindsolveit/entities/letter_pair.dart';
import 'package:blindsolveit/entities/letter_scheme.dart';
import 'package:blindsolveit/entities/method.dart';
import 'package:blindsolveit/entities/move.dart';
import 'package:blindsolveit/entities/orientation.dart';
import 'package:blindsolveit/entities/outcome.dart';
import 'package:blindsolveit/entities/user_preferences.dart';
import 'package:blindsolveit/entities/word_associations.dart';
import 'package:blindsolveit/frameworks_drivers/app/attempt_providers.dart';
import 'package:blindsolveit/frameworks_drivers/app/cube_providers.dart';
import 'package:blindsolveit/frameworks_drivers/app/data_transfer_providers.dart';
import 'package:blindsolveit/frameworks_drivers/app/user_data_providers.dart';
import 'package:blindsolveit/frameworks_drivers/database/json_data_file_codec.dart';
import 'package:blindsolveit/frameworks_drivers/ui/app_sections.dart';
import 'package:blindsolveit/frameworks_drivers/ui/app_strings.dart';
import 'package:blindsolveit/frameworks_drivers/ui/data_screen.dart';
import 'package:blindsolveit/frameworks_drivers/ui/home_screen.dart';
import 'package:blindsolveit/use_cases/interfaces/i_user_data_repository.dart';

import '../../fixtures/fake_cube_connection.dart';
import '../../fixtures/fake_file_transfer.dart';
import '../../fixtures/fake_user_data_repository.dart';
import '../../fixtures/review_attempts.dart';
import '../../fixtures/setup_moves_data_of.dart';

const _codec = JsonDataFileCodec();

final _wf = LetterPair('W', 'F');

WordAssociations _associations() => WordAssociations({_wf: 'Wi-Fi'});

/// Il testo di un file di esportazione valido di [package].
String _fileOf(DataPackage package) => _codec.encode(package);

UserPreferences _yellowTopPreferences() => UserPreferences(
  method: Method.oldPochmann,
  scheme: LetterScheme.speffz,
  orientation: Orientation.fromTopAndFront(top: Face.down, front: Face.front),
);

void main() {
  late FakeUserDataRepository repository;
  late FakeFileTransfer files;
  late FakeCubeConnection connection;

  setUp(() {
    repository = FakeUserDataRepository();
    files = FakeFileTransfer();
    connection = FakeCubeConnection();
  });

  /// La sezione (o [home]) con il deposito, il passaggio dei file e il cubo
  /// finti, su uno schermo alto perché ci stia tutto. Con [settle] falso si
  /// ferma subito dopo la prima immagine, quando i dati non sono ancora
  /// letti. Con [open] il database si apre in un altro modo, per provarne il
  /// fallimento.
  Future<void> showScreen(
    WidgetTester tester, {
    Widget home = const DataScreen(),
    Size size = const Size(400, 2400),
    bool settle = true,
    Future<IUserDataRepository> Function()? open,
  }) async {
    await tester.binding.setSurfaceSize(size);
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final Future<IUserDataRepository> Function() openRepository =
        open ?? () async => repository;
    await tester.pumpWidget(
      ProviderScope(
        // Un provider che fallisce non si riprova da solo: la prova guarda lo
        // stato di errore, senza timer in attesa.
        retry: (_, _) => null,
        overrides: [
          userDataRepositoryProvider.overrideWith((ref) => openRepository()),
          fileTransferProvider.overrideWithValue(files),
          cubeConnectionProvider.overrideWithValue(connection),
        ],
        child: MaterialApp(home: home),
      ),
    );
    if (settle) {
      await tester.pumpAndSettle();
    }
  }

  Future<void> tapKey(WidgetTester tester, Key key) async {
    await tester.tap(find.byKey(key));
    await tester.pumpAndSettle();
  }

  /// Tocca il pulsante che apre la conferma e avanza di qualche immagine,
  /// senza aspettare che tutto si fermi: con la conferma aperta l'operazione
  /// è ancora in corso e la barra non finisce di muoversi, quindi
  /// `pumpAndSettle` non tornerebbe mai.
  Future<void> tapKeyOpeningConfirm(WidgetTester tester, Key key) async {
    await tester.tap(find.byKey(key));
    await tester.pump();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
  }

  /// Il testo della scritta con l'esito dell'ultima operazione.
  String noticeText(WidgetTester tester) {
    final text = tester.widget<Text>(
      find.descendant(
        of: find.byKey(dataNoticeKey),
        matching: find.byType(Text),
      ),
    );
    return text.data!;
  }

  /// Vero se la scritta con l'esito è sul colore dell'errore.
  bool noticeIsError(WidgetTester tester) {
    final theme = Theme.of(tester.element(find.byKey(dataNoticeKey)));
    final card = tester.widget<Card>(find.byKey(dataNoticeKey));
    return card.color == theme.colorScheme.errorContainer;
  }

  /// Vero se tutti i pulsanti delle schede sono spenti.
  bool allButtonsDisabled(WidgetTester tester) {
    for (final category in DataCategory.values) {
      final export = tester.widget<OutlinedButton>(
        find.byKey(dataExportKey(category)),
      );
      final import = tester.widget<FilledButton>(
        find.byKey(dataImportKey(category)),
      );
      if (export.onPressed != null || import.onPressed != null) {
        return false;
      }
    }
    return true;
  }

  /// Vero se tutti i pulsanti delle schede sono accesi.
  bool allButtonsEnabled(WidgetTester tester) {
    for (final category in DataCategory.values) {
      final export = tester.widget<OutlinedButton>(
        find.byKey(dataExportKey(category)),
      );
      final import = tester.widget<FilledButton>(
        find.byKey(dataImportKey(category)),
      );
      if (export.onPressed == null || import.onPressed == null) {
        return false;
      }
    }
    return true;
  }

  /// Il contenuto del file salvato, letto come JSON.
  Map<String, Object?> savedJson() {
    return jsonDecode(files.savedFiles.single.content) as Map<String, Object?>;
  }

  group('DataScreen: lettura', () {
    testWidgets('prima della lettura mostra il caricamento', (tester) async {
      await showScreen(tester, settle: false);

      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      expect(find.byKey(dataCardKey(DataCategory.solves)), findsNothing);
    });

    testWidgets('letto tutto mostra il titolo e la spiegazione', (
      tester,
    ) async {
      await showScreen(tester);

      expect(find.text(AppStrings.sectionData), findsOneWidget);
      expect(find.text(AppStrings.dataIntro), findsOneWidget);
      expect(find.byType(CircularProgressIndicator), findsNothing);
    });

    testWidgets("all'inizio non ci sono esito né barra di attesa", (
      tester,
    ) async {
      await showScreen(tester);

      expect(find.byKey(dataNoticeKey), findsNothing);
      expect(find.byKey(dataBusyKey), findsNothing);
      expect(allButtonsEnabled(tester), isTrue);
    });

    testWidgets('ci sono quattro schede, una per categoria', (tester) async {
      await showScreen(tester);

      expect(find.byType(Card), findsNWidgets(4));
      for (final category in DataCategory.values) {
        expect(find.byKey(dataCardKey(category)), findsOneWidget);
      }
    });

    for (final category in DataCategory.values) {
      testWidgets('la scheda di ${category.key} ha testi e due pulsanti', (
        tester,
      ) async {
        await showScreen(tester);
        final card = find.byKey(dataCardKey(category));

        expect(
          find.descendant(
            of: card,
            matching: find.text(AppStrings.dataCategoryName(category)),
          ),
          findsOneWidget,
        );
        expect(
          find.descendant(
            of: card,
            matching: find.text(AppStrings.dataCategoryHint(category)),
          ),
          findsOneWidget,
        );
        expect(
          find.descendant(
            of: find.byKey(dataExportKey(category)),
            matching: find.text(AppStrings.dataExport),
          ),
          findsOneWidget,
        );
        expect(
          find.descendant(
            of: find.byKey(dataImportKey(category)),
            matching: find.text(AppStrings.dataImport),
          ),
          findsOneWidget,
        );
      });
    }

    testWidgets('se il database non si apre mostra errore e Riprovare', (
      tester,
    ) async {
      await showScreen(
        tester,
        open: () async => throw StateError('database non disponibile'),
      );

      expect(find.text(AppStrings.dataUnavailable), findsOneWidget);
      expect(find.byKey(dataRetryKey), findsOneWidget);
      expect(find.byKey(dataCardKey(DataCategory.solves)), findsNothing);
    });

    testWidgets('Riprovare riapre il database e mostra la sezione', (
      tester,
    ) async {
      var opens = 0;
      await showScreen(
        tester,
        open: () async {
          opens++;
          if (opens == 1) {
            throw StateError('database non disponibile');
          }
          return repository;
        },
      );

      await tapKey(tester, dataRetryKey);

      expect(opens, 2);
      expect(find.text(AppStrings.dataUnavailable), findsNothing);
      expect(find.byKey(dataCardKey(DataCategory.solves)), findsOneWidget);
    });

    testWidgets("se riprovando fallisce ancora resta l'errore", (tester) async {
      var opens = 0;
      await showScreen(
        tester,
        open: () async {
          opens++;
          throw StateError('database non disponibile');
        },
      );

      await tapKey(tester, dataRetryKey);

      expect(opens, 2);
      expect(find.text(AppStrings.dataUnavailable), findsOneWidget);
    });
  });

  group('DataScreen: esportazione', () {
    testWidgets("senza solve dice che non c'è niente da esportare", (
      tester,
    ) async {
      await showScreen(tester);

      await tapKey(tester, dataExportKey(DataCategory.solves));

      expect(
        noticeText(tester),
        AppStrings.dataNothingToExport(DataCategory.solves),
      );
      expect(noticeIsError(tester), isFalse);
      expect(files.saveCalls, 0);
    });

    testWidgets('con solve salvate le fa salvare e lo dice', (tester) async {
      await repository.saveAttempt(reviewAttempt(), Outcome.success);
      await showScreen(tester);

      await tapKey(tester, dataExportKey(DataCategory.solves));

      final fileName = files.savedFiles.single.fileName;
      expect(fileName, matches(RegExp(r'^blindsolveit_solves_\d{8}\.json$')));
      expect(noticeText(tester), AppStrings.dataExported);
      expect(noticeIsError(tester), isFalse);
    });

    testWidgets('il file delle solve ha intestazione e una solve', (
      tester,
    ) async {
      await repository.saveAttempt(reviewAttempt(), Outcome.success);
      await showScreen(tester);

      await tapKey(tester, dataExportKey(DataCategory.solves));

      final json = savedJson();
      expect(json['app'], 'BlindSolveIT');
      expect(json['category'], 'solves');
      final data = json['data']! as Map<String, Object?>;
      expect(data['solves'], hasLength(1));
    });

    testWidgets('esporta le preferenze', (tester) async {
      await showScreen(tester);

      await tapKey(tester, dataExportKey(DataCategory.preferences));

      expect(savedJson()['category'], 'preferences');
      expect(files.savedFiles.single.fileName, contains('_preferences_'));
    });

    testWidgets('esporta le setup moves e gli algoritmi', (tester) async {
      await showScreen(tester);

      await tapKey(tester, dataExportKey(DataCategory.setupMoves));

      expect(savedJson()['category'], 'setup_moves');
      expect(files.savedFiles.single.fileName, contains('_setup_moves_'));
    });

    testWidgets("senza associazioni compilate non c'è niente da esportare", (
      tester,
    ) async {
      await showScreen(tester);

      await tapKey(tester, dataExportKey(DataCategory.associations));

      expect(
        noticeText(tester),
        AppStrings.dataNothingToExport(DataCategory.associations),
      );
      expect(files.saveCalls, 0);
    });

    testWidgets('esporta le associazioni compilate', (tester) async {
      repository.wordAssociations = _associations();
      await showScreen(tester);

      await tapKey(tester, dataExportKey(DataCategory.associations));

      final data = savedJson()['data']! as Map<String, Object?>;
      expect(data['lines'], ['WF: Wi-Fi']);
    });

    testWidgets('esportare non cambia i dati', (tester) async {
      repository.wordAssociations = _associations();
      await showScreen(tester);

      await tapKey(tester, dataExportKey(DataCategory.associations));
      await tapKey(tester, dataExportKey(DataCategory.preferences));

      expect(repository.wordAssociationsSaveCalls, 0);
      expect(repository.preferencesSaveCalls, 0);
      expect(repository.setupMovesSaveCalls, 0);
      expect(repository.addCalls, 0);
    });

    testWidgets("se l'utente annulla il salvataggio non c'è nessun esito", (
      tester,
    ) async {
      files.userCancelsSave = true;
      await showScreen(tester);

      await tapKey(tester, dataExportKey(DataCategory.preferences));

      expect(files.saveCalls, 1);
      expect(find.byKey(dataNoticeKey), findsNothing);
      expect(allButtonsEnabled(tester), isTrue);
    });

    testWidgets("se il salvataggio fallisce l'esito è un errore", (
      tester,
    ) async {
      files.saveFailure = StateError('nessuna app');
      await showScreen(tester);

      await tapKey(tester, dataExportKey(DataCategory.preferences));

      expect(noticeText(tester), AppStrings.dataExportFailed);
      expect(noticeIsError(tester), isTrue);
    });

    testWidgets("se le solve non si leggono l'esito è un errore", (
      tester,
    ) async {
      repository.loadFailure = StateError('database chiuso');
      await showScreen(tester);

      await tapKey(tester, dataExportKey(DataCategory.solves));

      expect(noticeText(tester), AppStrings.dataExportFailed);
      expect(noticeIsError(tester), isTrue);
    });

    testWidgets("mentre esporta i pulsanti sono spenti e c'è la barra", (
      tester,
    ) async {
      files.saveGate = Completer<void>();
      await showScreen(tester);

      await tester.tap(find.byKey(dataExportKey(DataCategory.preferences)));
      await tester.pump();
      await tester.pump();

      expect(find.byKey(dataBusyKey), findsOneWidget);
      expect(allButtonsDisabled(tester), isTrue);

      files.saveGate!.complete();
      await tester.pumpAndSettle();

      expect(find.byKey(dataBusyKey), findsNothing);
      expect(allButtonsEnabled(tester), isTrue);
      expect(find.byKey(dataNoticeKey), findsOneWidget);
    });

    testWidgets('un esito nuovo prende il posto di quello di prima', (
      tester,
    ) async {
      await showScreen(tester);
      await tapKey(tester, dataExportKey(DataCategory.solves));
      final first = noticeText(tester);

      await tapKey(tester, dataExportKey(DataCategory.preferences));

      expect(noticeText(tester), isNot(first));
      expect(find.byKey(dataNoticeKey), findsOneWidget);
    });
  });

  group('DataScreen: importazione delle solve', () {
    testWidgets('aggiunge le solve senza chiedere conferma', (tester) async {
      files.pickResult = _fileOf(
        SolvesPackage([reviewSaved(savedAt: DateTime.utc(2026, 11, 1))]),
      );
      await showScreen(tester);

      await tapKey(tester, dataImportKey(DataCategory.solves));

      expect(find.byType(AlertDialog), findsNothing);
      expect(repository.saved, hasLength(1));
      expect(noticeText(tester), '1 solve importata.');
      expect(noticeIsError(tester), isFalse);
    });

    testWidgets('le solve già presenti si dicono, senza duplicarle', (
      tester,
    ) async {
      final solve = reviewSaved(savedAt: DateTime.utc(2026, 11, 1));
      await repository.addAttempts([solve]);
      files.pickResult = _fileOf(SolvesPackage([solve]));
      await showScreen(tester);

      await tapKey(tester, dataImportKey(DataCategory.solves));

      expect(repository.saved, hasLength(1));
      expect(noticeText(tester), 'Nessuna solve importata (1 già presente).');
    });

    testWidgets('esportare e importare in un deposito vuoto', (tester) async {
      await repository.saveAttempt(reviewAttempt(), Outcome.success);
      await showScreen(tester);
      await tapKey(tester, dataExportKey(DataCategory.solves));
      repository.saved.clear();
      files.pickResult = files.savedFiles.single.content;

      await tapKey(tester, dataImportKey(DataCategory.solves));

      expect(repository.saved, hasLength(1));
      expect(noticeText(tester), '1 solve importata.');
    });

    testWidgets("se la scrittura fallisce l'esito è un errore", (tester) async {
      files.pickResult = _fileOf(SolvesPackage([reviewSaved()]));
      repository.addFailure = StateError('database chiuso');
      await showScreen(tester);

      await tapKey(tester, dataImportKey(DataCategory.solves));

      expect(noticeText(tester), AppStrings.dataImportFailed);
      expect(noticeIsError(tester), isTrue);
      expect(repository.saved, isEmpty);
    });
  });

  group('DataScreen: conferma della sostituzione', () {
    Future<void> openConfirm(WidgetTester tester) async {
      files.pickResult = _fileOf(AssociationsPackage(_associations()));
      await showScreen(tester);
      await tapKeyOpeningConfirm(
        tester,
        dataImportKey(DataCategory.associations),
      );
    }

    testWidgets('prima di sostituire compare la conferma', (tester) async {
      await openConfirm(tester);

      expect(find.byType(AlertDialog), findsOneWidget);
      expect(
        find.text(AppStrings.dataConfirmTitle(DataCategory.associations)),
        findsOneWidget,
      );
      expect(
        find.text(
          AppStrings.dataConfirmBody(AssociationsPackage(_associations())),
        ),
        findsOneWidget,
      );
    });

    testWidgets('la conferma ha Annullare e Sostituire', (tester) async {
      await openConfirm(tester);

      expect(
        find.descendant(
          of: find.byKey(dataConfirmCancelKey),
          matching: find.text(AppStrings.dataConfirmCancel),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: find.byKey(dataConfirmKey),
          matching: find.text(AppStrings.dataConfirmReplace),
        ),
        findsOneWidget,
      );
    });

    testWidgets('finché non si conferma niente cambia', (tester) async {
      await openConfirm(tester);

      expect(repository.wordAssociationsSaveCalls, 0);
      expect(find.byKey(dataNoticeKey), findsNothing);
    });

    testWidgets('Sostituire salva e chiude la conferma', (tester) async {
      await openConfirm(tester);

      await tapKey(tester, dataConfirmKey);

      expect(find.byType(AlertDialog), findsNothing);
      expect(repository.wordAssociations, _associations());
      expect(noticeText(tester), '1 associazione importata.');
      expect(noticeIsError(tester), isFalse);
    });

    testWidgets('Annullare non cambia niente e non dà esito', (tester) async {
      await openConfirm(tester);

      await tapKey(tester, dataConfirmCancelKey);

      expect(find.byType(AlertDialog), findsNothing);
      expect(repository.wordAssociationsSaveCalls, 0);
      expect(find.byKey(dataNoticeKey), findsNothing);
      expect(allButtonsEnabled(tester), isTrue);
    });

    testWidgets('chiudere la finestra toccando fuori vale Annullare', (
      tester,
    ) async {
      await openConfirm(tester);

      await tester.tapAt(const Offset(5, 5));
      await tester.pumpAndSettle();

      expect(find.byType(AlertDialog), findsNothing);
      expect(repository.wordAssociationsSaveCalls, 0);
      expect(find.byKey(dataNoticeKey), findsNothing);
    });

    testWidgets('sostituire le associazioni toglie quelle di prima', (
      tester,
    ) async {
      repository.wordAssociations = WordAssociations({
        LetterPair('A', 'B'): 'Albero',
      });
      await openConfirm(tester);

      await tapKey(tester, dataConfirmKey);

      expect(repository.wordAssociations, _associations());
    });

    testWidgets('se la scrittura fallisce restano le associazioni di prima', (
      tester,
    ) async {
      repository.wordAssociations = WordAssociations({
        LetterPair('A', 'B'): 'Albero',
      });
      await openConfirm(tester);
      repository.wordAssociationsFailure = StateError('database chiuso');

      await tapKey(tester, dataConfirmKey);

      expect(noticeText(tester), AppStrings.dataImportFailed);
      expect(noticeIsError(tester), isTrue);
      expect(repository.wordAssociations.filledCount, 1);
    });

    testWidgets("le preferenze: conferma, salva e cambia l'orientazione", (
      tester,
    ) async {
      files.pickResult = _fileOf(PreferencesPackage(_yellowTopPreferences()));
      await showScreen(tester);

      await tapKeyOpeningConfirm(
        tester,
        dataImportKey(DataCategory.preferences),
      );

      expect(
        find.text(AppStrings.dataConfirmTitle(DataCategory.preferences)),
        findsOneWidget,
      );
      await tapKey(tester, dataConfirmKey);

      final container = ProviderScope.containerOf(
        tester.element(find.byType(DataScreen)),
      );
      expect(repository.preferences, _yellowTopPreferences());
      expect(
        container.read(orientationPreferenceProvider).current,
        _yellowTopPreferences().orientation,
      );
      expect(noticeText(tester), AppStrings.dataPreferencesImported);
    });

    testWidgets('le setup moves: conferma e salva', (tester) async {
      final data = setupMovesDataOf(edgeAlgorithm: "R U R' U'");
      files.pickResult = _fileOf(SetupMovesPackage(data));
      await showScreen(tester);

      await tapKeyOpeningConfirm(
        tester,
        dataImportKey(DataCategory.setupMoves),
      );

      expect(
        find.text(AppStrings.dataConfirmTitle(DataCategory.setupMoves)),
        findsOneWidget,
      );
      await tapKey(tester, dataConfirmKey);

      expect(repository.setupMoves, data);
      expect(noticeText(tester), AppStrings.dataSetupMovesImported);
    });

    testWidgets('esportare e importare le associazioni dà le stesse', (
      tester,
    ) async {
      repository.wordAssociations = _associations();
      await showScreen(tester);
      await tapKey(tester, dataExportKey(DataCategory.associations));
      repository.wordAssociations = WordAssociations.empty;
      files.pickResult = files.savedFiles.single.content;

      await tapKeyOpeningConfirm(
        tester,
        dataImportKey(DataCategory.associations),
      );
      await tapKey(tester, dataConfirmKey);

      expect(repository.wordAssociations, _associations());
    });
  });

  group('DataScreen: file scelto', () {
    testWidgets("se l'utente annulla la scelta non succede niente", (
      tester,
    ) async {
      files.pickResult = null;
      await showScreen(tester);

      await tapKey(tester, dataImportKey(DataCategory.associations));

      expect(files.pickCalls, 1);
      expect(find.byType(AlertDialog), findsNothing);
      expect(find.byKey(dataNoticeKey), findsNothing);
      expect(allButtonsEnabled(tester), isTrue);
    });

    testWidgets('un file che non è JSON dà un esito di file non valido', (
      tester,
    ) async {
      files.pickResult = 'non sono json';
      await showScreen(tester);

      await tapKey(tester, dataImportKey(DataCategory.associations));

      expect(
        noticeText(tester),
        'File non valido: Il file non è un testo JSON valido',
      );
      expect(noticeIsError(tester), isTrue);
      expect(find.byType(AlertDialog), findsNothing);
      expect(repository.wordAssociationsSaveCalls, 0);
    });

    testWidgets("il file di un'altra categoria non si importa", (tester) async {
      files.pickResult = _fileOf(PreferencesPackage(_yellowTopPreferences()));
      await showScreen(tester);

      await tapKey(tester, dataImportKey(DataCategory.associations));

      expect(noticeText(tester), contains("un'altra categoria"));
      expect(noticeIsError(tester), isTrue);
      expect(repository.wordAssociationsSaveCalls, 0);
    });

    testWidgets('un file che non si apre dà un esito di file non leggibile', (
      tester,
    ) async {
      files.pickFailure = StateError('permesso negato');
      await showScreen(tester);

      await tapKey(tester, dataImportKey(DataCategory.solves));

      expect(noticeText(tester), AppStrings.dataUnreadableFile);
      expect(noticeIsError(tester), isTrue);
    });

    testWidgets('un file che non è testo dà un esito di file non valido', (
      tester,
    ) async {
      files.pickFailure = const FormatException('Il file non è un testo');
      await showScreen(tester);

      await tapKey(tester, dataImportKey(DataCategory.solves));

      expect(noticeText(tester), 'File non valido: Il file non è un testo');
    });

    testWidgets("mentre l'utente sceglie il file i pulsanti sono spenti", (
      tester,
    ) async {
      files.pickGate = Completer<void>();
      await showScreen(tester);

      await tester.tap(find.byKey(dataImportKey(DataCategory.solves)));
      await tester.pump();
      await tester.pump();

      expect(find.byKey(dataBusyKey), findsOneWidget);
      expect(allButtonsDisabled(tester), isTrue);

      files.pickGate!.complete();
      await tester.pumpAndSettle();

      expect(find.byKey(dataBusyKey), findsNothing);
      expect(allButtonsEnabled(tester), isTrue);
    });
  });

  group('DataScreen: una sola attività', () {
    testWidgets('non ha barra in basso, menu laterale né schede', (
      tester,
    ) async {
      await showScreen(tester);

      final scaffold = tester.widget<Scaffold>(find.byType(Scaffold));
      expect(scaffold.bottomNavigationBar, isNull);
      expect(scaffold.drawer, isNull);
      expect(scaffold.endDrawer, isNull);
      expect(find.byType(NavigationBar), findsNothing);
      expect(find.byType(BottomNavigationBar), findsNothing);
      expect(find.byType(NavigationRail), findsNothing);
      expect(find.byType(TabBar), findsNothing);
    });

    testWidgets('non offre le altre sezioni né la connessione', (tester) async {
      await showScreen(tester);

      for (final section in AppSections.all) {
        if (section.title == AppStrings.sectionData) {
          continue;
        }
        expect(find.text(section.title), findsNothing, reason: section.title);
      }
      expect(find.text(AppStrings.connectionOpen), findsNothing);
    });

    testWidgets('non usa il cubo', (tester) async {
      files.pickResult = _fileOf(AssociationsPackage(_associations()));
      await showScreen(tester);

      await tapKey(tester, dataExportKey(DataCategory.preferences));
      await tapKeyOpeningConfirm(
        tester,
        dataImportKey(DataCategory.associations),
      );
      await tapKey(tester, dataConfirmKey);

      expect(connection.calls, isEmpty);
    });

    testWidgets('dalla schermata iniziale si apre la sezione', (tester) async {
      await showScreen(
        tester,
        home: const HomeScreen(),
        size: const Size(400, 4000),
      );

      await tester.tap(find.text(AppStrings.sectionData));
      await tester.pumpAndSettle();

      expect(find.byType(DataScreen), findsOneWidget);
      expect(find.byKey(dataCardKey(DataCategory.solves)), findsOneWidget);
    });
  });
}
