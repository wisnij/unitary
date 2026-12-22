import 'package:flutter_test/flutter_test.dart';

import 'package:unitary/core/domain/models/unit_list.dart';
import 'package:unitary/core/domain/models/unit_repository.dart';
import 'package:unitary/core/domain/parser/ast.dart';
import 'package:unitary/core/domain/parser/expression_parser.dart';
import 'package:unitary/features/worksheet/data/predefined_worksheets.dart';
import 'package:unitary/features/worksheet/models/worksheet.dart';

void main() {
  late ExpressionParser parser;

  group('predefinedWorksheets', () {
    setUpAll(() {
      parser = ExpressionParser(repo: UnitRepository.withPredefinedUnits());
    });

    test('contains exactly 12 templates', () {
      expect(predefinedWorksheets, hasLength(12));
    });

    test('all template ids are distinct', () {
      final ids = predefinedWorksheets.map((t) => t.id).toList();
      expect(ids.toSet(), hasLength(ids.length));
    });

    test('all templates have non-empty rows', () {
      for (final template in predefinedWorksheets) {
        expect(template.rows, isNotEmpty, reason: '${template.id} has no rows');
      }
    });

    test('every row kind matches parseQuery result', () {
      for (final template in predefinedWorksheets) {
        for (final row in template.rows) {
          final node = parser.parseQuery(row.expression);
          final reason =
              '${template.id}/${row.expression}: parseQuery returned '
              '${node.runtimeType} but kind is ${row.kind.runtimeType}';
          if (node is FunctionNameNode) {
            expect(row.kind, isA<FunctionRow>(), reason: reason);
          } else if (node is UnitListNode) {
            expect(row.kind, isA<UnitListRow>(), reason: reason);
            expect(
              node.mode,
              UnitListMode.plain,
              reason: '${template.id}/${row.expression} has a terminator',
            );
          } else {
            expect(row.kind, isA<UnitRow>(), reason: reason);
          }
        }
      }
    });

    /// The value a row is ordered by: its first member's for a unit list
    /// row, its expression's otherwise.
    double magnitudeOf(WorksheetRow row) {
      if (row.kind is UnitListRow) {
        final node = parser.parseQuery(row.expression) as UnitListNode;
        return parser.evaluate(node.members.first.text).value;
      }
      return parser.evaluate(row.expression).value;
    }

    test('magnitude-ordered templates are ordered smallest to largest', () {
      for (final template in predefinedWorksheets) {
        if (template.ordering != WorksheetOrdering.magnitude) {
          continue;
        }
        WorksheetRow? prev;
        double? prevValue;
        for (final row in template.rows) {
          final value = magnitudeOf(row);
          if (prev != null) {
            final isList = row.kind is UnitListRow;
            final prevIsList = prev.kind is UnitListRow;
            if (value == prevValue && isList == prevIsList) {
              expect(
                row.expression.compareTo(prev.expression) >= 0,
                isTrue,
                reason:
                    '${template.id}: equal-magnitude rows "${row.expression}" '
                    'and "${prev.expression}" are in wrong expression order',
              );
            } else if (value == prevValue) {
              expect(
                isList,
                isTrue,
                reason:
                    '${template.id}: unit list row "${prev.expression}" comes '
                    'before plain row "${row.expression}" of equal magnitude',
              );
            } else {
              expect(
                value,
                greaterThan(prevValue!),
                reason:
                    '${template.id}: "${row.expression}" ($value) is smaller '
                    'than "${prev.expression}" ($prevValue)',
              );
            }
          }
          prev = row;
          prevValue = value;
        }
      }
    });

    test('each unit list row follows the row of its first member', () {
      final expected = {
        'angle': ('degree', '°;′;″'),
        'length': ('ft', 'ft;in'),
        'mass': ('lb', 'lb;oz'),
        'time': ('hr', 'hr;min;sec'),
      };
      for (final MapEntry(key: id, value: (plain, list)) in expected.entries) {
        final expressions = predefinedWorksheets
            .firstWhere((t) => t.id == id)
            .rows
            .map((r) => r.expression)
            .toList();
        expect(
          expressions.indexOf(list),
          expressions.indexOf(plain) + 1,
          reason: '$id: "$list" should follow "$plain"',
        );
      }
    });

    test('unit list rows have the expected labels', () {
      final labels = {
        for (final template in predefinedWorksheets)
          for (final row in template.rows)
            if (row.kind is UnitListRow) row.expression: row.label,
      };
      expect(labels, {
        '°;′;″': 'degree-min-sec',
        'ft;in': 'foot-inch',
        'lb;oz': 'pound-ounce',
        'hr;min;sec': 'hour-min-sec',
      });
    });

    test(
      'all UnitRow expressions in each template resolve to the same dimension',
      () {
        for (final template in predefinedWorksheets) {
          final unitRows = template.rows
              .where((r) => r.kind is UnitRow)
              .toList();
          if (unitRows.length < 2) {
            continue;
          }
          final refDim = parser.evaluate(unitRows.first.expression).dimension;
          for (final row in template.rows.where((r) => r.kind is UnitListRow)) {
            final node = parser.parseQuery(row.expression) as UnitListNode;
            for (final member in node.members) {
              expect(
                parser.evaluate(member.text).dimension,
                refDim,
                reason: '${template.id}/${row.expression}/${member.text}',
              );
            }
          }
          for (final row in unitRows.skip(1)) {
            final dim = parser.evaluate(row.expression).dimension;
            expect(
              dim,
              refDim,
              reason:
                  '${template.id}/${row.expression}: dimension $dim does not match '
                  '${unitRows.first.expression} ($refDim)',
            );
          }
        }
      },
    );

    test('alphabetical-ordered templates are ordered by label', () {
      for (final template in predefinedWorksheets) {
        if (template.ordering != WorksheetOrdering.alphabetical) {
          continue;
        }
        String? prevLabel;
        for (final row in template.rows) {
          if (prevLabel != null) {
            expect(
              row.label.compareTo(prevLabel) >= 0,
              isTrue,
              reason:
                  '${template.id}: "${row.label}" comes before "$prevLabel" '
                  'but should be alphabetically later',
            );
          }
          prevLabel = row.label;
        }
      }
    });

    group('angle template', () {
      late WorksheetTemplate template;
      setUp(() {
        template = predefinedWorksheets.firstWhere((t) => t.id == 'angle');
      });

      test('has id "angle" and name "Angle"', () {
        expect(template.id, equals('angle'));
        expect(template.name, equals('Angle'));
      });

      test('has 11 rows', () {
        expect(template.rows, hasLength(11));
      });

      test('°;′;″ is the only UnitListRow; the rest are UnitRow', () {
        for (final row in template.rows) {
          expect(
            row.kind,
            row.expression == '°;′;″' ? isA<UnitListRow>() : isA<UnitRow>(),
            reason: row.expression,
          );
        }
      });

      test('contains expected expressions', () {
        final expressions = template.rows.map((r) => r.expression).toList();
        expect(
          expressions,
          containsAll([
            'mas',
            'arcsec',
            'seclongitude',
            'arcmin',
            'gon',
            'degree',
            '°;′;″',
            'radian',
            'sextant',
            'rightangle',
            'circle',
          ]),
        );
      });
    });

    group('length template', () {
      late WorksheetTemplate template;
      setUp(() {
        template = predefinedWorksheets.firstWhere((t) => t.id == 'length');
      });

      test('has 11 rows', () {
        expect(template.rows, hasLength(11));
      });

      test('ft;in is the only UnitListRow; the rest are UnitRow', () {
        for (final row in template.rows) {
          expect(
            row.kind,
            row.expression == 'ft;in' ? isA<UnitListRow>() : isA<UnitRow>(),
            reason: row.expression,
          );
        }
      });

      test('contains expected expressions', () {
        final expressions = template.rows.map((r) => r.expression).toList();
        expect(
          expressions,
          containsAll([
            'µm',
            'mm',
            'cm',
            'in',
            'ft',
            'ft;in',
            'yd',
            'm',
            'km',
            'mi',
            'nmi',
          ]),
        );
      });
    });

    group('mass template', () {
      late WorksheetTemplate template;
      setUp(() {
        template = predefinedWorksheets.firstWhere((t) => t.id == 'mass');
      });

      test('has 11 rows', () {
        expect(template.rows, hasLength(11));
      });

      test('lb;oz is the only UnitListRow; the rest are UnitRow', () {
        for (final row in template.rows) {
          expect(
            row.kind,
            row.expression == 'lb;oz' ? isA<UnitListRow>() : isA<UnitRow>(),
            reason: row.expression,
          );
        }
      });

      test('contains expected expressions', () {
        final expressions = template.rows.map((r) => r.expression).toList();
        expect(
          expressions,
          containsAll([
            'µg',
            'mg',
            'g',
            'oz',
            'lb',
            'lb;oz',
            'kg',
            'stone',
            'uston',
            't',
            'brton',
          ]),
        );
      });
    });

    group('time template', () {
      late WorksheetTemplate template;
      setUp(() {
        template = predefinedWorksheets.firstWhere((t) => t.id == 'time');
      });

      test('has 11 rows', () {
        expect(template.rows, hasLength(11));
      });

      test('hr;min;sec is the only UnitListRow; the rest are UnitRow', () {
        for (final row in template.rows) {
          expect(
            row.kind,
            row.expression == 'hr;min;sec'
                ? isA<UnitListRow>()
                : isA<UnitRow>(),
            reason: row.expression,
          );
        }
      });

      test('contains expected expressions', () {
        final expressions = template.rows.map((r) => r.expression).toList();
        expect(
          expressions,
          containsAll([
            'ns',
            'µs',
            'ms',
            's',
            'min',
            'hr',
            'hr;min;sec',
            'd',
            'wk',
            'yr',
            'century',
          ]),
        );
      });
    });

    group('temperature template', () {
      late WorksheetTemplate template;
      setUp(() {
        template = predefinedWorksheets.firstWhere(
          (t) => t.id == 'temperature',
        );
      });

      test('has ordering none', () {
        expect(template.ordering, equals(WorksheetOrdering.none));
      });

      test('has 6 rows', () {
        expect(template.rows, hasLength(6));
      });

      test('contains expected expressions', () {
        final expressions = template.rows.map((r) => r.expression).toList();
        expect(
          expressions,
          containsAll([
            'K',
            'tempC',
            'tempF',
            'degR',
            'tempreaumur',
            'gasmark',
          ]),
        );
      });
    });

    group('volume template', () {
      late WorksheetTemplate template;
      setUp(() {
        template = predefinedWorksheets.firstWhere((t) => t.id == 'volume');
      });

      test('has 10 rows', () {
        expect(template.rows, hasLength(10));
      });

      test('contains expected expressions', () {
        final expressions = template.rows.map((r) => r.expression).toList();
        expect(
          expressions,
          containsAll([
            'mL',
            'tsp',
            'tbsp',
            'floz',
            'cup',
            'pt',
            'qt',
            'L',
            'gal',
            'bbl',
          ]),
        );
      });
    });

    group('area template', () {
      late WorksheetTemplate template;
      setUp(() {
        template = predefinedWorksheets.firstWhere((t) => t.id == 'area');
      });

      test('has 10 rows', () {
        expect(template.rows, hasLength(10));
      });

      test('contains expected expressions', () {
        final expressions = template.rows.map((r) => r.expression).toList();
        expect(
          expressions,
          containsAll([
            'mm^2',
            'cm^2',
            'in^2',
            'ft^2',
            'yd^2',
            'm^2',
            'acre',
            'ha',
            'km^2',
            'mi^2',
          ]),
        );
      });
    });

    group('speed template', () {
      late WorksheetTemplate template;
      setUp(() {
        template = predefinedWorksheets.firstWhere((t) => t.id == 'speed');
      });

      test('has 10 rows', () {
        expect(template.rows, hasLength(10));
      });

      test('all rows are UnitRow', () {
        for (final row in template.rows) {
          expect(row.kind, isA<UnitRow>());
        }
      });

      test('contains expected expressions', () {
        final expressions = template.rows.map((r) => r.expression).toList();
        expect(
          expressions,
          containsAll([
            'm/min',
            'in/s',
            'km/hr',
            'ft/s',
            'mph',
            'knot',
            'm/s',
            'mach',
            'km/s',
            'c',
          ]),
        );
      });
    });

    group('pressure template', () {
      late WorksheetTemplate template;
      setUp(() {
        template = predefinedWorksheets.firstWhere((t) => t.id == 'pressure');
      });

      test('has 10 rows', () {
        expect(template.rows, hasLength(10));
      });

      test('contains expected expressions', () {
        final expressions = template.rows.map((r) => r.expression).toList();
        expect(
          expressions,
          containsAll([
            'Pa',
            'mbar',
            'mmHg',
            'Torr',
            'kPa',
            'inHg',
            'psi',
            'bar',
            'atm',
            'MPa',
          ]),
        );
      });
    });

    group('energy template', () {
      late WorksheetTemplate template;
      setUp(() {
        template = predefinedWorksheets.firstWhere((t) => t.id == 'energy');
      });

      test('has 10 rows', () {
        expect(template.rows, hasLength(10));
      });

      test('contains expected expressions', () {
        final expressions = template.rows.map((r) => r.expression).toList();
        expect(
          expressions,
          containsAll([
            'eV',
            'erg',
            'J',
            'cal_th',
            'kJ',
            'BTU',
            'Wh',
            'kcal',
            'kWh',
            'ton tnt',
          ]),
        );
      });
    });

    group('currency template', () {
      late WorksheetTemplate template;
      setUp(() {
        template = predefinedWorksheets.firstWhere((t) => t.id == 'currency');
      });

      test('has id "currency", name "Currency", and alphabetical ordering', () {
        expect(template.id, equals('currency'));
        expect(template.name, equals('Currency'));
        expect(template.ordering, equals(WorksheetOrdering.alphabetical));
      });

      test('has exactly 12 rows, all UnitRow', () {
        expect(template.rows, hasLength(12));
        for (final row in template.rows) {
          expect(
            row.kind,
            isA<UnitRow>(),
            reason: '${row.expression} is not UnitRow',
          );
        }
      });

      test('contains expected ISO code expressions', () {
        final expressions = template.rows.map((r) => r.expression).toSet();
        expect(
          expressions,
          equals({
            'AUD',
            'CAD',
            'CHF',
            'CNY',
            'EUR',
            'GBP',
            'HKD',
            'JPY',
            'KRW',
            'MXN',
            'SGD',
            'USD',
          }),
        );
      });

      test('has spelled-out currency name labels', () {
        final byExpression = {
          for (final row in template.rows) row.expression: row.label,
        };
        expect(byExpression['USD'], equals('United States dollar'));
        expect(byExpression['CHF'], equals('Swiss franc'));
        expect(byExpression['EUR'], equals('Euro'));
        expect(byExpression['GBP'], equals('British pound'));
      });

      test('rows are in alphabetical label order', () {
        final labels = template.rows.map((r) => r.label).toList();
        expect(labels, equals(labels.toList()..sort()));
      });
    });

    group('digital-storage template', () {
      late WorksheetTemplate template;
      setUp(() {
        template = predefinedWorksheets.firstWhere(
          (t) => t.id == 'digital-storage',
        );
      });

      test('has 10 rows', () {
        expect(template.rows, hasLength(10));
      });

      test('contains SI and IEC units interleaved', () {
        final expressions = template.rows.map((r) => r.expression).toList();
        expect(
          expressions,
          containsAll([
            'bit',
            'B',
            'kB',
            'KiB',
            'MB',
            'MiB',
            'GB',
            'GiB',
            'TB',
            'TiB',
          ]),
        );
      });
    });

    group('banners', () {
      test('currency template declares the currency-rates banner', () {
        final currency = predefinedWorksheets.firstWhere(
          (t) => t.id == 'currency',
        );
        expect(currency.banner, isA<CurrencyRatesBanner>());
      });

      test('no other template declares a banner', () {
        for (final template in predefinedWorksheets) {
          if (template.id == 'currency') {
            continue;
          }
          expect(
            template.banner,
            isNull,
            reason: '${template.id} should not declare a banner',
          );
        }
      });
    });
  });
}
