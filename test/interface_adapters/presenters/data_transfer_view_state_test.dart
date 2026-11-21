import 'package:flutter_test/flutter_test.dart';

import 'package:blindsolveit/entities/data_category.dart';
import 'package:blindsolveit/interface_adapters/presenters/data_transfer_view_state.dart';
import 'package:blindsolveit/use_cases/data_transfer_service.dart';

void main() {
  group('DataTransferNoticeKind', () {
    final failures = {
      DataTransferNoticeKind.exported: false,
      DataTransferNoticeKind.nothingToExport: false,
      DataTransferNoticeKind.exportFailed: true,
      DataTransferNoticeKind.imported: false,
      DataTransferNoticeKind.invalidFile: true,
      DataTransferNoticeKind.unreadableFile: true,
      DataTransferNoticeKind.importFailed: true,
    };

    for (final MapEntry(key: kind, value: expected) in failures.entries) {
      test('isFailure di ${kind.name} è $expected', () {
        expect(kind.isFailure, expected);
      });
    }

    test('i casi provati sono tutti quelli che ci sono', () {
      expect(failures.keys, DataTransferNoticeKind.values);
    });
  });

  group('DataTransferNotice', () {
    test('due esiti uguali sono uguali', () {
      const first = DataTransferNotice(
        DataTransferNoticeKind.exported,
        DataCategory.solves,
        detail: 'a.json',
      );
      const second = DataTransferNotice(
        DataTransferNoticeKind.exported,
        DataCategory.solves,
        detail: 'a.json',
      );

      expect(first, second);
      expect(first.hashCode, second.hashCode);
    });

    test('il genere diverso fa esiti diversi', () {
      const notice = DataTransferNotice(
        DataTransferNoticeKind.exported,
        DataCategory.solves,
      );

      expect(
        notice,
        isNot(
          const DataTransferNotice(
            DataTransferNoticeKind.exportFailed,
            DataCategory.solves,
          ),
        ),
      );
    });

    test('la categoria diversa fa esiti diversi', () {
      const notice = DataTransferNotice(
        DataTransferNoticeKind.exported,
        DataCategory.solves,
      );

      expect(
        notice,
        isNot(
          const DataTransferNotice(
            DataTransferNoticeKind.exported,
            DataCategory.preferences,
          ),
        ),
      );
    });

    test('il riepilogo diverso fa esiti diversi', () {
      const notice = DataTransferNotice(
        DataTransferNoticeKind.imported,
        DataCategory.solves,
        summary: ImportSummary(category: DataCategory.solves, count: 1),
      );

      expect(
        notice,
        isNot(
          const DataTransferNotice(
            DataTransferNoticeKind.imported,
            DataCategory.solves,
            summary: ImportSummary(category: DataCategory.solves, count: 2),
          ),
        ),
      );
    });

    test('il dettaglio diverso fa esiti diversi', () {
      const notice = DataTransferNotice(
        DataTransferNoticeKind.invalidFile,
        DataCategory.solves,
        detail: 'uno',
      );

      expect(
        notice,
        isNot(
          const DataTransferNotice(
            DataTransferNoticeKind.invalidFile,
            DataCategory.solves,
            detail: 'due',
          ),
        ),
      );
    });

    test('riepilogo e dettaglio partono vuoti', () {
      const notice = DataTransferNotice(
        DataTransferNoticeKind.nothingToExport,
        DataCategory.associations,
      );

      expect(notice.summary, isNull);
      expect(notice.detail, isNull);
    });

    test('toString dà genere e chiave della categoria', () {
      const notice = DataTransferNotice(
        DataTransferNoticeKind.nothingToExport,
        DataCategory.setupMoves,
      );

      expect(
        notice.toString(),
        'DataTransferNotice(nothingToExport, setup_moves)',
      );
    });
  });

  group('DataTransferViewState', () {
    test('lo stato iniziale non è occupato e non ha esito', () {
      const state = DataTransferViewState();

      expect(state.busy, isFalse);
      expect(state.notice, isNull);
    });

    test('due stati uguali sono uguali', () {
      const notice = DataTransferNotice(
        DataTransferNoticeKind.exported,
        DataCategory.solves,
      );

      expect(
        const DataTransferViewState(notice: notice),
        const DataTransferViewState(notice: notice),
      );
      expect(
        const DataTransferViewState(notice: notice).hashCode,
        const DataTransferViewState(notice: notice).hashCode,
      );
    });

    test('occupato e non occupato sono diversi', () {
      expect(
        const DataTransferViewState(busy: true),
        isNot(const DataTransferViewState()),
      );
    });

    test("l'esito diverso fa stati diversi", () {
      expect(
        const DataTransferViewState(
          notice: DataTransferNotice(
            DataTransferNoticeKind.exported,
            DataCategory.solves,
          ),
        ),
        isNot(const DataTransferViewState()),
      );
    });

    test('toString dice se è occupato', () {
      expect(
        const DataTransferViewState(busy: true).toString(),
        'DataTransferViewState(busy: true, null)',
      );
    });
  });
}
