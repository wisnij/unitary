import 'package:flutter_test/flutter_test.dart';
import 'package:unitary/core/domain/errors.dart';
import 'package:unitary/core/domain/models/unit_list.dart';
import 'package:unitary/core/domain/models/unit_repository.dart';
import 'package:unitary/core/domain/parser/expression_parser.dart';
import 'package:unitary/core/domain/services/unit_list_breakdown.dart';

void main() {
  late UnitRepository repo;
  late ExpressionParser parser;

  setUpAll(() {
    repo = UnitRepository.withPredefinedUnits();
    parser = ExpressionParser(repo: repo);
  });

  UnitListBreakdown breakDown(
    String input,
    List<String> members,
    UnitListMode mode, {
    int precision = 8,
  }) => breakDownUnitList(
    input: parser.evaluate(input),
    members: [
      for (final m in members) (text: m, value: parser.evaluate(m)),
    ],
    mode: mode,
    precision: precision,
    dimensionlessIds: repo.dimensionlessIds,
  );

  /// Matches a part on [memberIndex] with a count close to [count].
  Matcher part(int memberIndex, num count, {required bool whole}) =>
      isA<UnitListPart>()
          .having((p) => p.memberIndex, 'memberIndex', memberIndex)
          .having((p) => p.count, 'count', closeTo(count, 1e-6))
          .having((p) => p.isWhole, 'isWhole', whole);

  group('breakDownUnitList modes', () {
    test('plain mode puts the remainder on the last member', () {
      final b = breakDown('1 m', ['ft', 'in', '1|8in'], UnitListMode.plain);
      expect(b.negative, isFalse);
      expect(b.rounded, isFalse);
      expect(b.parts, [
        part(0, 3, whole: true),
        part(1, 3, whole: true),
        part(2, 2.9606299, whole: false),
      ]);
    });

    test('repeat-last mode separates the last whole count', () {
      final b = breakDown('1 m', [
        'ft',
        'in',
        '1|8in',
      ], UnitListMode.repeatLast);
      expect(b.rounded, isFalse);
      expect(b.parts, [
        part(0, 3, whole: true),
        part(1, 3, whole: true),
        part(2, 2, whole: true),
        part(2, 0.96062992, whole: false),
      ]);
    });

    test('round-down mode discards the remainder', () {
      final b = breakDown('1 m', [
        'ft',
        'in',
        '1|8in',
      ], UnitListMode.roundDown);
      expect(b.parts, [
        part(0, 3, whole: true),
        part(1, 3, whole: true),
        part(2, 2, whole: true),
      ]);
      expect(b.rounded, isTrue);
    });
  });

  group('breakDownUnitList zero handling', () {
    test('exact result stops early', () {
      final b = breakDown('1 day', ['hour', 'min', 'sec'], UnitListMode.plain);
      expect(b.parts, [part(0, 24, whole: true)]);
    });

    test('exact result in round-down mode is not marked rounded', () {
      final b = breakDown('1 day', [
        'hr',
        'min',
        'sec',
      ], UnitListMode.roundDown);
      expect(b.parts, [part(0, 24, whole: true)]);
      expect(b.rounded, isFalse);
    });

    test('zero parts in the middle are skipped', () {
      final b = breakDown('1.01 ft', ['ft', 'in', '1|8in'], UnitListMode.plain);
      expect(b.parts, [part(0, 1, whole: true), part(2, 0.96, whole: false)]);
    });

    test('leading zero parts are skipped', () {
      final b = breakDown('1 oz', ['lb', 'oz'], UnitListMode.plain);
      expect(b.parts, [part(1, 1, whole: true)]);
    });

    test('floating-point dust is treated as zero', () {
      final b = breakDown('1 ft', ['in', '1|8in'], UnitListMode.plain);
      expect(b.parts, [part(0, 12, whole: true)]);
    });

    test('counts snap upward within the tolerance', () {
      final b = breakDown('2.9999999999 ft', ['ft', 'in'], UnitListMode.plain);
      expect(b.parts, [part(0, 3, whole: true)]);
    });

    test('low precision keeps a visible remainder', () {
      final b = breakDown(
        '12.4 ft',
        ['ft', 'in'],
        UnitListMode.plain,
        precision: 2,
      );
      expect(b.parts, [part(0, 12, whole: true), part(1, 4.8, whole: false)]);
    });

    test('low precision drops an invisible remainder', () {
      final b = breakDown(
        '12.04 ft',
        ['ft', 'in'],
        UnitListMode.plain,
        precision: 2,
      );
      expect(b.parts, [part(0, 12, whole: true)]);
    });

    test('a last count that displays as whole is marked whole', () {
      // 1/4 in is exactly two eighths, up to floating-point error.
      final b = breakDown('0.25 in', ['in', '1|8in'], UnitListMode.plain);
      expect(b.parts, [part(1, 2, whole: true)]);
    });

    test('zero input gives zero of the last member', () {
      final b = breakDown('0 m', ['ft', 'in'], UnitListMode.plain);
      expect(b.negative, isFalse);
      expect(b.parts, [part(1, 0, whole: true)]);
    });

    test('zero input in repeat-last mode gives zero of the last member', () {
      final b = breakDown('0 m', ['ft', 'in'], UnitListMode.repeatLast);
      expect(b.parts, [part(1, 0, whole: true)]);
    });

    test('all-zero round-down result gives zero of the last member', () {
      final b = breakDown('1 mm', ['ft', 'in'], UnitListMode.roundDown);
      expect(b.parts, [part(1, 0, whole: true)]);
      expect(b.rounded, isTrue);
    });

    test('zero input in round-down mode is not marked rounded', () {
      final b = breakDown('0 m', ['ft', 'in'], UnitListMode.roundDown);
      expect(b.parts, [part(1, 0, whole: true)]);
      expect(b.rounded, isFalse);
    });
  });

  group('breakDownUnitList sign', () {
    test('negative input', () {
      final b = breakDown('-1 m', ['ft', 'in'], UnitListMode.plain);
      expect(b.negative, isTrue);
      expect(b.parts, [
        part(0, 3, whole: true),
        part(1, 3.3700787, whole: false),
      ]);
    });

    test('negative input rounds toward zero in round-down mode', () {
      final b = breakDown('-1 m', ['ft', 'in'], UnitListMode.roundDown);
      expect(b.negative, isTrue);
      expect(b.rounded, isTrue);
      expect(b.parts, [part(0, 3, whole: true), part(1, 3, whole: true)]);
    });
  });

  group('breakDownUnitList negative members', () {
    test('negative first member rounds its count toward zero', () {
      final b = breakDown('1 m', ['-1 ft', 'in'], UnitListMode.plain);
      expect(b.negative, isFalse);
      expect(b.parts, [
        part(0, -3, whole: true),
        part(1, 3.3700787, whole: false),
      ]);
    });

    test('negative input with a negative member', () {
      final b = breakDown('-1 m', ['-1 ft', 'in'], UnitListMode.plain);
      expect(b.negative, isTrue);
      expect(b.parts, [
        part(0, -3, whole: true),
        part(1, 3.3700787, whole: false),
      ]);
    });

    test('negative last member takes a negative fractional count', () {
      final b = breakDown('1 m', ['ft', '-1 in'], UnitListMode.plain);
      expect(b.parts, [
        part(0, 3, whole: true),
        part(1, -3.3700787, whole: false),
      ]);
    });

    test('every member negative', () {
      final b = breakDown('1 m', ['-1 ft', '-1 in'], UnitListMode.plain);
      expect(b.parts, [
        part(0, -3, whole: true),
        part(1, -3.3700787, whole: false),
      ]);
    });

    test('repeat-last mode with a negative last member', () {
      final b = breakDown('1 m', ['ft', '-1 in'], UnitListMode.repeatLast);
      expect(b.parts, [
        part(0, 3, whole: true),
        part(1, -3, whole: true),
        part(1, -0.37007874, whole: false),
      ]);
    });

    test('round-down mode with a negative last member', () {
      final b = breakDown('1 m', ['ft', '-1 in'], UnitListMode.roundDown);
      expect(b.parts, [part(0, 3, whole: true), part(1, -3, whole: true)]);
      expect(b.rounded, isTrue);
    });

    test('negative member count snaps within the tolerance', () {
      final b = breakDown('2.9999999999 ft', [
        '-1 ft',
        'in',
      ], UnitListMode.plain);
      expect(b.parts, [part(0, -3, whole: true)]);
    });
  });

  group('breakDownUnitList errors', () {
    test('zero-valued member raises division by zero', () {
      expect(
        () => breakDown('1 m', ['0 ft', 'in'], UnitListMode.plain),
        throwsA(
          isA<EvalException>().having(
            (e) => e.message,
            'message',
            'Division by zero',
          ),
        ),
      );
    });

    test('member not conformable with the first member', () {
      expect(
        () => breakDown('1 m', ['ft', 'kg'], UnitListMode.plain),
        throwsA(
          isA<DimensionException>().having(
            (e) => e.message,
            'message',
            allOf(contains('"kg"'), contains('"ft"')),
          ),
        ),
      );
    });

    test('input not conformable with the list', () {
      expect(
        () => breakDown('1 m', ['lb', 'oz'], UnitListMode.plain),
        throwsA(
          isA<DimensionException>().having(
            (e) => e.message,
            'message',
            startsWith('Cannot convert'),
          ),
        ),
      );
    });

    test('the member check runs before the input check', () {
      expect(
        () => breakDown('1 s', ['ft', 'kg'], UnitListMode.plain),
        throwsA(
          isA<DimensionException>().having(
            (e) => e.message,
            'message',
            contains('"kg"'),
          ),
        ),
      );
    });

    test('dimensionless units are ignored in conformability', () {
      final b = breakDown('23.437754 deg', [
        'deg',
        'arcmin',
        'arcsec',
      ], UnitListMode.plain);
      expect(b.parts.first, part(0, 23, whole: true));
    });

    test('a plain number converts to an angle list', () {
      // Radians are dimensionless, so 1 converts to 57 deg + 17.75 arcmin.
      final b = breakDown('1', ['deg', 'arcmin'], UnitListMode.plain);
      expect(b.parts, [
        part(0, 57, whole: true),
        part(1, 17.746771, whole: false),
      ]);
    });

    test('an empty member list is rejected', () {
      expect(
        () => breakDownUnitList(
          input: parser.evaluate('1 m'),
          members: const [],
          mode: UnitListMode.plain,
          precision: 8,
        ),
        throwsArgumentError,
      );
    });
  });
}
