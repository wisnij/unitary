import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:unitary/core/domain/models/unit_list.dart';
import 'package:unitary/core/domain/models/unit_repository_provider.dart';
import 'package:unitary/features/freeform/state/freeform_history_provider.dart';
import 'package:unitary/features/freeform/state/freeform_provider.dart';
import 'package:unitary/features/freeform/state/freeform_state.dart';
import 'package:unitary/features/settings/state/settings_provider.dart';

import '../../../helpers/repository_overrides.dart';

void main() {
  late ProviderContainer container;

  setUp(() async {
    final repos = await TestRepositories.create();
    container = ProviderContainer(overrides: repos.overrides);
    final repo = container.read(unitRepositoryProvider);
    for (final (id, definition) in [
      ('ftin', 'ft;in;1|8 in'),
      ('ftin2', 'ft;in;1|2 in'),
      ('hms', 'hr;min;sec'),
    ]) {
      if (repo.findUnitList(id) == null) {
        repo.registerUnitList(UnitListAlias.fromDefinition(id, definition));
      }
    }
  });

  tearDown(() {
    container.dispose();
  });

  EvaluationResult evaluate(String input, String output) {
    container.read(freeformProvider.notifier).evaluate(input, output);
    return container.read(freeformProvider);
  }

  UnitListConversionResult convert(String input, String output) {
    final state = evaluate(input, output);
    expect(state, isA<UnitListConversionResult>());
    return state as UnitListConversionResult;
  }

  Matcher errorContaining(String text) => isA<EvaluationError>().having(
    (e) => e.message,
    'message',
    contains(text),
  );

  group('Unit list conversion', () {
    test('plain list result', () {
      final result = convert('m', 'ft;in;1|8in');
      expect(result.formattedResult, '= 3 ft + 3 in + 2.9606299 × 1|8in');
      expect(result.roundingNote, isNull);
    });

    test('symbol members are not spaced', () {
      expect(
        convert('45.5 degree', '°;′;″').formattedResult,
        '= 45° + 30′',
      );
    });

    test('fractional count on a symbol member is not spaced', () {
      expect(convert('1.5 arcsec', '′;″').formattedResult, '= 1.5″');
    });

    test('repeat-last list result', () {
      final result = convert('m', 'ft;in;1|8in;');
      expect(
        result.formattedResult,
        '= 3 ft + 3 in + 2|8in + 0.96062992 × 1|8in',
      );
      expect(result.roundingNote, isNull);
    });

    test('round-down list result', () {
      final result = convert('m', 'ft;in;1|8in;;');
      expect(result.formattedResult, '= 3 ft + 3 in + 2|8in');
      expect(result.roundingNote, 'rounded down to nearest 1|8in');
    });

    test('zero input shows zero of an unfolded fraction member', () {
      expect(convert('0 m', 'ftin').formattedResult, '= 0 × 1|8 in');
    });

    test('all-zero round-down result shows the rounding note', () {
      final result = convert('1 mm', 'ft;in;;');
      expect(result.formattedResult, '= 0 in');
      expect(result.roundingNote, 'rounded down to nearest in');
    });

    test('member containing + is parenthesized, not folded', () {
      expect(
        convert('1 in', 'ft;1|8 in + 1 mm;;').formattedResult,
        '= 6 (1|8 in + 1 mm)',
      );
    });

    test('exact result shows one part', () {
      expect(convert('day', 'hour;min;sec').formattedResult, '= 24 hour');
    });

    test('count equal to the denominator is not folded', () {
      expect(convert('cup', '1|2 cup;').formattedResult, '= 2 × 1|2 cup');
    });

    test('negative result', () {
      expect(
        convert('-1 m', 'ft;in').formattedResult,
        '= -3 ft - 3.3700787 in',
      );
    });

    test('negative member', () {
      expect(
        convert('m', '-1 ft;in').formattedResult,
        '= -3 (-1 ft) + 3.3700787 in',
      );
    });

    test('negative input with a negative member', () {
      expect(
        convert('-1 m', '-1 ft;in').formattedResult,
        '= --3 (-1 ft) - 3.3700787 in',
      );
    });

    test('negative last member in repeat-last mode', () {
      expect(
        convert('m', 'ft;-1 in;').formattedResult,
        '= 3 ft + -3 (-1 in) + -0.37007874 (-1 in)',
      );
    });

    test('zero result has no rounding note', () {
      final result = convert('0 m', 'ft;in;;');
      expect(result.formattedResult, '= 0 in');
      expect(result.roundingNote, isNull);
    });

    test('expression input', () {
      expect(convert('5 ft + 3 in', 'ft;in').formattedResult, '= 5 ft + 3 in');
    });

    test('function call member', () {
      // tempF(60) is an absolute temperature in K, conformable with K.
      final result = convert('300 K', 'tempF(60);K');
      expect(result.formattedResult, startsWith('= 1 tempF(60)'));
    });

    test('dimensionless units are ignored', () {
      final result = convert('23.437754 deg', 'deg;arcmin;arcsec');
      expect(result.formattedResult, startsWith('= 23 deg + 26 arcmin'));
    });

    test('uses the precision setting for the zero tolerance', () {
      container.read(settingsProvider.notifier).updatePrecision(2);
      expect(convert('12.04 ft', 'ft;in').formattedResult, '= 12 ft');
      expect(convert('12.4 ft', 'ft;in').formattedResult, '= 12 ft + 4.8 in');
    });
  });

  group('Unit list conversion errors', () {
    test('member not conformable with the first member', () {
      expect(
        evaluate('m', 'ft;kg'),
        isA<EvaluationError>().having(
          (e) => e.message,
          'message',
          allOf(contains('kg'), contains('ft')),
        ),
      );
    });

    test('input not conformable with the list', () {
      expect(evaluate('m', 'lb;oz'), errorContaining('Cannot convert'));
    });

    test('zero-valued member', () {
      expect(evaluate('m', '0 ft;in'), errorContaining('Division by zero'));
    });

    test('malformed list', () {
      expect(evaluate('m', 'ft;;in'), isA<EvaluationError>());
    });

    test('unit list in the Convert-from field with a target', () {
      expect(evaluate('ft;in', 'm'), isA<EvaluationError>());
    });

    test('unit list alone in the Convert-from field', () {
      expect(
        evaluate('ft;in', ''),
        errorContaining('only allowed as a conversion target'),
      );
    });
  });

  group('Unit list aliases', () {
    test('alias is the same as its definition', () {
      final alias = convert('m', 'ftin');
      final typed = convert('m', 'ft;in;1|8 in');
      expect(alias.formattedResult, typed.formattedResult);
      expect(alias.formattedResult, '= 3 ft + 3 in + 2.9606299 × 1|8 in');
    });

    test('alias with trailing semicolon', () {
      final alias = convert('m', 'ftin;');
      final typed = convert('m', 'ft;in;1|8 in;');
      expect(alias.formattedResult, typed.formattedResult);
    });

    test('alias with trailing double semicolon', () {
      final alias = convert('m', 'ftin;;');
      final typed = convert('m', 'ft;in;1|8 in;;');
      expect(alias.formattedResult, typed.formattedResult);
      expect(alias.roundingNote, typed.roundingNote);
    });

    test('name with a trailing digit resolves to the alias', () {
      expect(
        convert('m', 'ftin2').formattedResult,
        '= 3 ft + 3 in + 0.74015748 × 1|2 in',
      );
    });

    test('alias in the Convert-from field shows its definition', () {
      final state = evaluate('ftin', '');
      expect(state, isA<UnitListDefinitionResult>());
      final definition = state as UnitListDefinitionResult;
      expect(definition.label, 'ftin =');
      expect(definition.definition, 'ft;in;1|8 in');
    });

    test('alias with a terminator in the Convert-from field is an error', () {
      expect(evaluate('ftin;', ''), isA<EvaluationError>());
    });

    test('alias in a list with other members', () {
      expect(evaluate('m', 'ftin;in'), isA<EvaluationError>());
    });

    test('alias after other members', () {
      expect(evaluate('m', 'ft;ftin'), isA<EvaluationError>());
    });

    test('alias inside an expression in the Convert-from field', () {
      expect(
        evaluate('5 ftin', 'm'),
        errorContaining('"ftin" can only be used alone as a conversion target'),
      );
    });

    test('alias inside an expression in the Convert-to field', () {
      expect(evaluate('m', '2 ftin'), isA<EvaluationError>());
    });
  });

  group('Unit list history', () {
    test('conversion is recorded with its result without "= "', () {
      evaluate('m', 'ft;in');
      final entry = container.read(freeformHistoryProvider).first;
      expect(entry.from, 'm');
      expect(entry.to, 'ft;in');
      expect(entry.result, '3 ft + 3.3700787 in');
    });

    test('the rounding note is not recorded', () {
      evaluate('m', 'ft;in;1|8in;;');
      expect(
        container.read(freeformHistoryProvider).first.result,
        '3 ft + 3 in + 2|8in',
      );
    });

    test('definition is recorded with an empty result', () {
      evaluate('ftin', '');
      final entry = container.read(freeformHistoryProvider).first;
      expect(entry.from, 'ftin');
      expect(entry.result, '');
    });
  });

  group('conformableBrowseEnabled', () {
    test('enabled for a unit list conversion', () {
      expect(
        conformableBrowseEnabled(
          const UnitListConversionResult(formattedResult: '= 3 ft'),
        ),
        isTrue,
      );
    });

    test('disabled for a unit list definition', () {
      expect(
        conformableBrowseEnabled(
          const UnitListDefinitionResult(
            label: 'ftin =',
            definition: 'ft;in;1|8 in',
          ),
        ),
        isFalse,
      );
    });
  });
}
