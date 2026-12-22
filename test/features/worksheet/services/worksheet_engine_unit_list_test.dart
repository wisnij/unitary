import 'package:flutter_test/flutter_test.dart';

import 'package:unitary/core/domain/models/unit_repository.dart';
import 'package:unitary/core/domain/parser/expression_parser.dart';
import 'package:unitary/features/settings/models/user_settings.dart';
import 'package:unitary/features/worksheet/models/worksheet.dart';
import 'package:unitary/features/worksheet/services/worksheet_engine.dart';

void main() {
  late ExpressionParser parser;
  final settings = UserSettings(precision: 8, notation: Notation.automatic);

  setUpAll(() {
    parser = ExpressionParser(repo: UnitRepository.withPredefinedUnits());
  });

  const lengthRows = [
    WorksheetRow(label: 'meter', expression: 'm', kind: UnitRow()),
    WorksheetRow(label: 'inch', expression: 'in', kind: UnitRow()),
    WorksheetRow(label: 'foot', expression: 'ft', kind: UnitRow()),
    WorksheetRow(label: 'foot-inch', expression: 'ft;in', kind: UnitListRow()),
  ];
  const listIndex = 3;

  List<WorksheetCellResult?> compute(
    List<WorksheetRow> rows,
    int sourceIndex,
    String sourceText,
  ) => computeWorksheet(
    rows: rows,
    sourceIndex: sourceIndex,
    sourceText: sourceText,
    parser: parser,
    settings: settings,
  ).values;

  group('unit list row as source', () {
    test('base is the sum of the segments', () {
      final values = compute(lengthRows, listIndex, '5;3');
      expect(values[listIndex], isNull);
      expect(values[1], const WorksheetCellResult.value('63'));
    });

    test('an empty segment counts as zero', () {
      final values = compute(lengthRows, listIndex, ';6');
      expect(values[2], const WorksheetCellResult.value('0.5'));
    });

    test('all segments empty clears the other rows', () {
      expect(compute(lengthRows, listIndex, ';'), everyElement(isNull));
    });

    test('an incomplete number clears the other rows', () {
      expect(compute(lengthRows, listIndex, '5;-'), everyElement(isNull));
    });

    test('negative segments', () {
      final values = compute(lengthRows, listIndex, '-5;-3');
      expect(values[1], const WorksheetCellResult.value('-63'));
    });

    test('a wrong segment count clears the other rows', () {
      expect(compute(lengthRows, listIndex, '5'), everyElement(isNull));
      expect(compute(lengthRows, listIndex, '5;3;1'), everyElement(isNull));
    });

    test('an alias row works as a source', () {
      const rows = [
        WorksheetRow(label: 'second', expression: 's', kind: UnitRow()),
        WorksheetRow(label: 'hms', expression: 'hms', kind: UnitListRow()),
      ];
      expect(
        compute(rows, 1, '1;30;0')[0],
        const WorksheetCellResult.value('5400'),
      );
    });
  });

  group('unit list row as target', () {
    test('breaks the value down into segments', () {
      final values = compute(lengthRows, 0, '1');
      expect(values[listIndex], const WorksheetCellResult.value('3;3.3700787'));
    });

    test('a member with no part shows zero', () {
      final values = compute(lengthRows, 1, '3');
      expect(values[listIndex], const WorksheetCellResult.value('0;3'));
    });

    test('a zero in the middle shows zero', () {
      const rows = [
        WorksheetRow(label: 'second', expression: 's', kind: UnitRow()),
        WorksheetRow(
          label: 'hour-min-sec',
          expression: 'hr;min;sec',
          kind: UnitListRow(),
        ),
      ];
      expect(
        compute(rows, 0, '3605')[1],
        const WorksheetCellResult.value('1;0;5'),
      );
    });

    test('a negative value puts the sign on every non-zero segment', () {
      final values = compute(lengthRows, 1, '-63');
      expect(values[listIndex], const WorksheetCellResult.value('-5;-3'));
    });

    test('a negative value leaves zero segments unsigned', () {
      final values = compute(lengthRows, 1, '-60');
      expect(values[listIndex], const WorksheetCellResult.value('-5;0'));
    });

    test('symbol unit members', () {
      const rows = [
        WorksheetRow(label: 'degree', expression: 'degree', kind: UnitRow()),
        WorksheetRow(
          label: 'degree-min-sec',
          expression: '°;′;″',
          kind: UnitListRow(),
        ),
      ];
      expect(
        compute(rows, 0, '45.5')[1],
        const WorksheetCellResult.value('45;30;0'),
      );
    });

    test('a target result reads back to the same value', () {
      final target = compute(lengthRows, 0, '1')[listIndex]!.text;
      final values = compute(lengthRows, listIndex, target);
      expect(double.parse(values[0]!.text), closeTo(1, 1e-7));
    });

    test('a dimension mismatch gives "wrong unit type"', () {
      const rows = [
        WorksheetRow(label: 'second', expression: 's', kind: UnitRow()),
        WorksheetRow(
          label: 'foot-inch',
          expression: 'ft;in',
          kind: UnitListRow(),
        ),
      ];
      expect(
        compute(rows, 0, '1')[1],
        const WorksheetCellResult.error('wrong unit type'),
      );
    });
  });

  group('invalid unit list rows', () {
    test('a trailing semicolon gives "error"', () {
      const rows = [
        WorksheetRow(label: 'meter', expression: 'm', kind: UnitRow()),
        WorksheetRow(label: 'bad', expression: 'ft;in;', kind: UnitListRow()),
      ];
      expect(
        compute(rows, 0, '1')[1],
        const WorksheetCellResult.error('error'),
      );
    });

    test('a non-list expression gives "error"', () {
      const rows = [
        WorksheetRow(label: 'meter', expression: 'm', kind: UnitRow()),
        WorksheetRow(label: 'bad', expression: 'ft', kind: UnitListRow()),
      ];
      expect(
        compute(rows, 0, '1')[1],
        const WorksheetCellResult.error('error'),
      );
    });

    test('an invalid list as the source clears the other rows', () {
      const rows = [
        WorksheetRow(label: 'meter', expression: 'm', kind: UnitRow()),
        WorksheetRow(label: 'bad', expression: 'ft;in;', kind: UnitListRow()),
      ];
      expect(compute(rows, 1, '1;2'), everyElement(isNull));
    });
  });

  group('unitListMemberTexts', () {
    test('returns the members of a written-out list', () {
      expect(unitListMemberTexts(parser, '°;′;″'), ['°', '′', '″']);
    });

    test('returns the members of an alias', () {
      expect(unitListMemberTexts(parser, 'hms'), ['hr', 'min', 'sec']);
    });

    test('keeps the member spacing', () {
      expect(unitListMemberTexts(parser, 'ft;in;1|8 in'), [
        'ft',
        'in',
        '1|8 in',
      ]);
    });

    test('returns null for a list with a terminator', () {
      expect(unitListMemberTexts(parser, 'ft;in;'), isNull);
    });

    test('returns null for an expression that is not a list', () {
      expect(unitListMemberTexts(parser, 'ft'), isNull);
      expect(unitListMemberTexts(parser, 'ft;'), isNull);
      expect(unitListMemberTexts(parser, '+'), isNull);
    });
  });

  group('unitListMemberNames', () {
    test("gives each member unit's main name", () {
      expect(unitListMemberNames(parser, 'ft;in'), ['foot', 'inch']);
      expect(unitListMemberNames(parser, '°;′;″'), [
        'degree',
        'arcmin',
        'arcsec',
      ]);
    });

    test('names the members of an alias', () {
      expect(unitListMemberNames(parser, 'hms'), ['hour', 'minute', 's']);
    });

    test('joins a prefix and its unit', () {
      expect(unitListMemberNames(parser, 'kft;ft'), ['kilofoot', 'foot']);
    });

    test('keeps the text of a member that is not a single unit', () {
      expect(unitListMemberNames(parser, 'ft;1|8 in'), ['foot', '1|8 in']);
    });

    test('returns null for an expression that is not a list', () {
      expect(unitListMemberNames(parser, 'ft;in;'), isNull);
      expect(unitListMemberNames(parser, 'ft'), isNull);
    });
  });
}
