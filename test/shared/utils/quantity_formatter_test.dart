import 'package:flutter_test/flutter_test.dart';

import 'package:unitary/core/domain/models/dimension.dart';
import 'package:unitary/core/domain/models/quantity.dart';
import 'package:unitary/core/domain/services/unit_list_breakdown.dart';
import 'package:unitary/features/settings/models/user_settings.dart';
import 'package:unitary/shared/utils/quantity_formatter.dart';

void main() {
  group('formatValue', () {
    group('automatic notation', () {
      test('formats integer value', () {
        expect(formatValue(42, precision: 6), '42');
      });

      test('formats value with fewer sig figs than precision', () {
        expect(formatValue(1609.344, precision: 6), '1609.34');
      });

      test('formats value truncated to precision', () {
        expect(formatValue(1.23456789, precision: 4), '1.235');
      });

      test('formats value at precision 2', () {
        expect(formatValue(3.14159, precision: 2), '3.1');
      });

      test('formats value at precision 10', () {
        expect(formatValue(3.14159265358979, precision: 10), '3.141592654');
      });

      test('formats small value with leading zeros', () {
        expect(formatValue(0.000123, precision: 4), '0.000123');
      });

      test('formats small value with higher precision', () {
        expect(formatValue(0.000123, precision: 6), '0.000123');
      });

      test('formats negative value', () {
        expect(formatValue(-42.5, precision: 6), '-42.5');
      });

      test('strips trailing zeros', () {
        expect(formatValue(1.5000, precision: 6), '1.5');
      });

      test('strips trailing zeros in exponential notation', () {
        expect(formatValue(1.5e20, precision: 4), '1.5e+20');
      });
    });

    group('scientific notation', () {
      test('formats large value', () {
        expect(
          formatValue(1609.344, precision: 6, notation: Notation.scientific),
          '1.609344e+3',
        );
      });

      test('formats small value', () {
        expect(
          formatValue(0.000123, precision: 4, notation: Notation.scientific),
          '1.2300e-4',
        );
      });

      test('formats value between 1 and 10', () {
        expect(
          formatValue(5.5, precision: 4, notation: Notation.scientific),
          '5.5000e+0',
        );
      });

      test('formats negative value', () {
        expect(
          formatValue(-1609.344, precision: 6, notation: Notation.scientific),
          '-1.609344e+3',
        );
      });

      test('formats value of exactly 1', () {
        expect(
          formatValue(1.0, precision: 4, notation: Notation.scientific),
          '1.0000e+0',
        );
      });

      test('formats very large value', () {
        expect(
          formatValue(6.022e23, precision: 4, notation: Notation.scientific),
          '6.0220e+23',
        );
      });

      test('formats very small value', () {
        expect(
          formatValue(1.6e-19, precision: 4, notation: Notation.scientific),
          '1.6000e-19',
        );
      });
    });

    group('engineering notation', () {
      test('exponent is multiple of 3 for large value', () {
        expect(
          formatValue(1609.344, precision: 6, notation: Notation.engineering),
          '1.609344e+3',
        );
      });

      test('exponent is multiple of 3 for small value', () {
        expect(
          formatValue(0.000123, precision: 4, notation: Notation.engineering),
          '123.0000e-6',
        );
      });

      test('value between 1 and 999 has exponent 0', () {
        expect(
          formatValue(42.0, precision: 4, notation: Notation.engineering),
          '42.0000e+0',
        );
      });

      test('value of 1000 has exponent 3', () {
        expect(
          formatValue(1000.0, precision: 4, notation: Notation.engineering),
          '1.0000e+3',
        );
      });

      test('value of 999999 has exponent 3', () {
        expect(
          formatValue(999999.0, precision: 4, notation: Notation.engineering),
          '999.9990e+3',
        );
      });

      test('value between 0.001 and 1 has exponent -3', () {
        expect(
          formatValue(0.05, precision: 4, notation: Notation.engineering),
          '50.0000e-3',
        );
      });

      test('negative value', () {
        expect(
          formatValue(-4200.0, precision: 4, notation: Notation.engineering),
          '-4.2000e+3',
        );
      });
    });

    group('special cases', () {
      test('zero returns 0 for decimal', () {
        expect(formatValue(0.0, precision: 6), '0');
      });

      test('zero returns 0 for scientific', () {
        expect(
          formatValue(0.0, precision: 6, notation: Notation.scientific),
          '0',
        );
      });

      test('zero returns 0 for engineering', () {
        expect(
          formatValue(0.0, precision: 6, notation: Notation.engineering),
          '0',
        );
      });

      test('positive infinity', () {
        expect(formatValue(double.infinity, precision: 6), 'Infinity');
      });

      test('negative infinity', () {
        expect(formatValue(double.negativeInfinity, precision: 6), '-Infinity');
      });

      test('infinity in scientific notation', () {
        expect(
          formatValue(
            double.infinity,
            precision: 6,
            notation: Notation.scientific,
          ),
          'Infinity',
        );
      });
    });
  });

  group('formatQuantity', () {
    test('formats dimensionless quantity with value only', () {
      final q = Quantity.dimensionless(42.0);
      expect(formatQuantity(q, precision: 6), '42');
    });

    test('formats quantity with single unit', () {
      final q = Quantity(1609.344, Dimension({'m': 1}));
      expect(formatQuantity(q, precision: 6), '1609.34 m');
    });

    test('formats quantity with compound dimension', () {
      final q = Quantity(8.0, Dimension({'kg': 1, 'm': 1, 's': -2}));
      expect(formatQuantity(q, precision: 6), '8 kg m / s^2');
    });

    test('respects notation setting', () {
      final q = Quantity(1609.344, Dimension({'m': 1}));
      expect(
        formatQuantity(q, precision: 6, notation: Notation.scientific),
        '1.609344e+3 m',
      );
    });

    test('respects precision setting', () {
      final q = Quantity(3.14159, Dimension({'m': 1}));
      expect(formatQuantity(q, precision: 2), '3.1 m');
    });

    test('zero with dimension', () {
      final q = Quantity(0.0, Dimension({'m': 1}));
      expect(formatQuantity(q, precision: 6), '0 m');
    });

    test('infinity with dimension', () {
      final q = Quantity(double.infinity, Dimension({'m': 1}));
      expect(formatQuantity(q, precision: 6), 'Infinity m');
    });

    group('reciprocal dimension display', () {
      test('reciprocal dimension with value 1 strips leading "1"', () {
        // "/s" evaluates to Quantity(1, 1/s); should display as "1 / s" not "1 1 / s"
        final q = Quantity(1.0, Dimension({'s': -1}));
        expect(formatQuantity(q, precision: 6), '1 / s');
      });

      test('reciprocal dimension with value 2 strips leading "1"', () {
        // "2/m" evaluates to Quantity(2, 1/m); should display as "2 / m" not "2 1 / m"
        final q = Quantity(2.0, Dimension({'m': -1}));
        expect(formatQuantity(q, precision: 6), '2 / m');
      });

      test(
        'mixed dimension (numerator and denominator) is displayed unchanged',
        () {
          final q = Quantity(5.0, Dimension({'m': 1, 's': -1}));
          expect(formatQuantity(q, precision: 6), '5 m / s');
        },
      );

      test('dimensionless quantity displays value only (no unit label)', () {
        final q = Quantity.dimensionless(3.0);
        expect(formatQuantity(q, precision: 6), '3');
      });
    });

    group('optional dimension parameter', () {
      test('provided non-reciprocal dimension string is used as-is', () {
        final q = Quantity(1.0, Dimension({'m': 1}));
        expect(formatQuantity(q, precision: 6, dimension: 'km'), '1 km');
      });

      test(
        'provided dimension string starting with "1 /" has leading "1 " stripped',
        () {
          final q = Quantity(3.0, Dimension({'s': -1}));
          expect(
            formatQuantity(q, precision: 6, dimension: '1 / Hz'),
            '3 / Hz',
          );
        },
      );

      test('omitting dimension param uses canonicalRepresentation', () {
        final q = Quantity(1609.344, Dimension({'m': 1}));
        expect(formatQuantity(q, precision: 6), '1609.34 m');
      });
    });
  });

  group('formatOutputUnit', () {
    test('plain unit is returned unchanged', () {
      expect(formatOutputUnit('km'), 'km');
    });

    test('unit with + is wrapped in parentheses', () {
      expect(formatOutputUnit('5ft + 1in'), '(5ft + 1in)');
    });

    test('unit with - is wrapped in parentheses', () {
      expect(formatOutputUnit('5ft - 1in'), '(5ft - 1in)');
    });

    test('unit starting with digit is prefixed with ×', () {
      expect(formatOutputUnit('5m'), '× 5m');
    });

    test('unit starting with . is prefixed with ×', () {
      expect(formatOutputUnit('.5m'), '× .5m');
    });

    test('unit with + and leading digit uses parentheses (rule 1 wins)', () {
      expect(formatOutputUnit('5ft + 1in'), '(5ft + 1in)');
    });

    test('empty string is returned unchanged', () {
      expect(formatOutputUnit(''), '');
    });
  });

  group('formatSpeech', () {
    test('words all structural symbols', () {
      expect(
        formatSpeech('= 8 kg m / s^2'),
        'equals 8 kg m per s to the power 2',
      );
    });

    test('words division without surrounding spaces', () {
      expect(formatSpeech('100 km/hr'), '100 km per hr');
    });

    test('words multiplication sign', () {
      expect(formatSpeech('0.5 × 5 km'), '0.5 times 5 km');
    });

    test('words asterisk multiplication in definition expressions', () {
      expect(formatSpeech('x * 9|5 + 32'), 'x times 9 over 5 plus 32');
    });

    test('words numeric division as "over"', () {
      expect(formatSpeech('1|2 m'), '1 over 2 m');
    });

    test('speaks positive exponent', () {
      expect(formatSpeech('1.5e+3 m'), '1.5 times 10 to the 3 m');
    });

    test('speaks negative exponent', () {
      expect(formatSpeech('2.0e-6 s'), '2.0 times 10 to the negative 6 s');
    });

    test('speaks exponent on negative mantissa', () {
      expect(formatSpeech('-1.5e+3 m'), '-1.5 times 10 to the 3 m');
    });

    test('combines exponent and symbol rewriting', () {
      expect(
        formatSpeech('= 1.5e+3 m / s'),
        'equals 1.5 times 10 to the 3 m per s',
      );
    });

    test('leaves unsigned scientific-style text unchanged', () {
      expect(formatSpeech('2e3 m'), '2e3 m');
    });

    test(
      'does not treat a signed form not preceded by a digit as an exponent',
      () {
        expect(formatSpeech('e+3'), 'e plus 3');
      },
    );

    test('words a semicolon', () {
      expect(
        formatSpeech('hms = hr;min;sec'),
        'hms equals hr semicolon min semicolon sec',
      );
    });

    test('words plus', () {
      expect(formatSpeech('= 3 ft + 3 in'), 'equals 3 ft plus 3 in');
    });

    test('words a spaced minus and keeps a leading sign', () {
      expect(formatSpeech('= -3 ft - 3 in'), 'equals -3 ft minus 3 in');
    });

    test('words a spaced minus in a parenthesized output unit', () {
      expect(formatSpeech('= 2 (5ft - 1in)'), 'equals 2 (5ft minus 1in)');
    });

    test('does not word the plus of an exponent', () {
      expect(
        formatSpeech('1.5e+3 ft + 2 in'),
        '1.5 times 10 to the 3 ft plus 2 in',
      );
    });

    test('does not word the minus of an exponent', () {
      expect(formatSpeech('2.0e-6 s'), '2.0 times 10 to the negative 6 s');
    });

    test('leaves an unspaced minus unchanged', () {
      expect(formatSpeech('-3 ft'), '-3 ft');
      expect(formatSpeech('s^-1'), 's to the power -1');
    });

    test('plain string passes through unchanged', () {
      expect(formatSpeech('42 meters'), '42 meters');
    });

    test('empty string is returned unchanged', () {
      expect(formatSpeech(''), '');
    });
  });

  group('isSymbolUnit', () {
    test('symbol-only member texts are symbols', () {
      for (final unit in ['°', '′', '″', '%', '\$']) {
        expect(isSymbolUnit(unit), isTrue, reason: unit);
      }
    });

    test('member texts with letters, digits, or spaces are not symbols', () {
      for (final unit in ['ft', 'min', 'µm', '1|8 in', '1|8in', 'm^2', '° ']) {
        expect(isSymbolUnit(unit), isFalse, reason: unit);
      }
    });

    test('empty text is not a symbol', () {
      expect(isSymbolUnit(''), isFalse);
    });
  });

  group('formatCountWithUnit', () {
    test('word units are separated by a space', () {
      expect(formatCountWithUnit('3', 'ft'), '3 ft');
    });

    test('symbol units are not separated', () {
      expect(formatCountWithUnit('45', '°'), '45°');
    });

    test('the unit is passed through formatOutputUnit', () {
      expect(formatCountWithUnit('2', '1|8 in'), '2 × 1|8 in');
      expect(formatCountWithUnit('3', '1|8 in + 1 mm'), '3 (1|8 in + 1 mm)');
    });
  });

  group('formatUnitListResult', () {
    String fmt(
      List<UnitListPart> parts,
      List<String> members, {
      bool negative = false,
      int precision = 8,
      Notation notation = Notation.automatic,
    }) => formatUnitListResult(
      UnitListBreakdown(negative: negative, rounded: false, parts: parts),
      members,
      precision: precision,
      notation: notation,
    );

    test('plain result with a fractional last part', () {
      expect(
        fmt(
          const [
            UnitListPart(0, 3, isWhole: true),
            UnitListPart(1, 3, isWhole: true),
            UnitListPart(2, 2.96062992126, isWhole: false),
          ],
          ['ft', 'in', '1|8in'],
        ),
        '= 3 ft + 3 in + 2.9606299 × 1|8in',
      );
    });

    test('whole count less than the denominator is folded', () {
      expect(
        fmt(
          const [
            UnitListPart(0, 3, isWhole: true),
            UnitListPart(1, 3, isWhole: true),
            UnitListPart(2, 2, isWhole: true),
            UnitListPart(2, 0.96062992126, isWhole: false),
          ],
          ['ft', 'in', '1|8in'],
        ),
        '= 3 ft + 3 in + 2|8in + 0.96062992 × 1|8in',
      );
    });

    test('folding keeps the member spacing', () {
      expect(
        fmt(const [UnitListPart(0, 3, isWhole: true)], ['1|8 in']),
        '= 3|8 in',
      );
    });

    test('count of 1 on a 1| member', () {
      expect(
        fmt(const [UnitListPart(0, 1, isWhole: true)], ['1|2 tsp']),
        '= 1|2 tsp',
      );
    });

    test('count equal to the denominator is not folded', () {
      expect(
        fmt(const [UnitListPart(0, 2, isWhole: true)], ['1|2 cup']),
        '= 2 × 1|2 cup',
      );
    });

    test('count greater than the denominator is not folded', () {
      expect(
        fmt(const [UnitListPart(0, 3, isWhole: true)], ['1|2 cup']),
        '= 3 × 1|2 cup',
      );
    });

    test('zero count is not folded', () {
      expect(
        fmt(const [UnitListPart(0, 0, isWhole: true)], ['1|8 in']),
        '= 0 × 1|8 in',
      );
    });

    test('member containing + is not folded', () {
      expect(
        fmt(const [UnitListPart(0, 3, isWhole: true)], ['1|8 in + 1 mm']),
        '= 3 (1|8 in + 1 mm)',
      );
    });

    test('member containing a spaced - is not folded', () {
      expect(
        fmt(const [UnitListPart(0, 3, isWhole: true)], ['1|8 in - 1 mm']),
        '= 3 (1|8 in - 1 mm)',
      );
    });

    test('member containing ^ is not folded', () {
      expect(
        fmt(const [UnitListPart(0, 2, isWhole: true)], ['1|8^2 in']),
        '= 2 × 1|8^2 in',
      );
    });

    test('member containing ** is not folded', () {
      expect(
        fmt(const [UnitListPart(0, 2, isWhole: true)], ['1|8**2 in']),
        '= 2 × 1|8**2 in',
      );
    });

    test('numerator other than 1 is not folded', () {
      expect(
        fmt(const [UnitListPart(0, 2, isWhole: true)], ['3|4 cup']),
        '= 2 × 3|4 cup',
      );
    });

    test('a leading digit member gets the × operator', () {
      expect(
        fmt(const [UnitListPart(0, 3, isWhole: true)], ['1 ft']),
        '= 3 × 1 ft',
      );
    });

    test('a member containing + or - is parenthesized', () {
      expect(
        fmt(const [UnitListPart(0, 2, isWhole: true)], ['ft + in']),
        '= 2 (ft + in)',
      );
    });

    test('negative result applies the sign to every part', () {
      expect(
        fmt(
          const [
            UnitListPart(0, 3, isWhole: true),
            UnitListPart(1, 3.37007874, isWhole: false),
          ],
          ['ft', 'in'],
          negative: true,
        ),
        '= -3 ft - 3.3700787 in',
      );
    });

    test('zero result', () {
      expect(
        fmt(const [UnitListPart(1, 0, isWhole: true)], ['ft', 'in']),
        '= 0 in',
      );
    });

    test('counts follow the precision', () {
      expect(
        fmt(
          const [
            UnitListPart(0, 12, isWhole: true),
            UnitListPart(1, 4.8, isWhole: false),
          ],
          ['ft', 'in'],
          precision: 2,
        ),
        '= 12 ft + 4.8 in',
      );
    });

    test('symbol members are not spaced', () {
      expect(
        fmt(
          const [
            UnitListPart(0, 45, isWhole: true),
            UnitListPart(1, 30, isWhole: true),
          ],
          ['°', '′', '″'],
        ),
        '= 45° + 30′',
      );
    });

    test('fractional count on a symbol member is not spaced', () {
      expect(
        fmt(const [UnitListPart(1, 1.5, isWhole: false)], ['′', '″']),
        '= 1.5″',
      );
    });

    test('counts follow the notation', () {
      expect(
        fmt(
          const [UnitListPart(0, 3, isWhole: true)],
          ['ft'],
          precision: 2,
          notation: Notation.scientific,
        ),
        '= 3.00e+0 ft',
      );
    });
  });

  group('formatUnitListRoundingNote', () {
    test('names the last member', () {
      expect(
        formatUnitListRoundingNote('1|8in'),
        'rounded down to nearest 1|8in',
      );
    });
  });
}
