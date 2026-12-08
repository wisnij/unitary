import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:unitary/core/domain/data/predefined_units.dart';
import 'package:unitary/core/domain/models/dimension.dart';
import 'package:unitary/core/domain/models/function.dart';
import 'package:unitary/core/domain/models/quantity.dart';
import 'package:unitary/core/domain/models/unit_repository.dart';
import 'package:unitary/core/domain/parser/ast.dart';
import 'package:unitary/core/domain/parser/expression_parser.dart';

/// Units whose expressions use language features the evaluator does not yet
/// support.  When support is added, remove the affected IDs and the test will
/// confirm they now resolve correctly.
const _knownEvalFailures = <String>{};

void main() {
  late UnitRepository repo;

  setUp(() {
    repo = UnitRepository.withPredefinedUnits();
  });

  group('Registration', () {
    test('registers a nonzero number of units', () {
      expect(repo.allUnits.length, greaterThan(0));
    });

    test('registers a nonzero number of prefixes', () {
      expect(repo.allPrefixes.length, greaterThan(0));
    });
  });

  group('Defined functions', () {
    late EvalContext ctx;

    setUp(() {
      ctx = EvalContext(repo: repo);
    });

    test('circlearea is registered as a DefinedFunction', () {
      expect(repo.findFunction('circlearea'), isA<DefinedFunction>());
    });

    test('circlearea has arity 1 and an inverse', () {
      final f = repo.findFunction('circlearea') as DefinedFunction;
      expect(f.arity, 1);
      expect(f.hasInverse, isTrue);
    });

    test('circlearea(3 m) returns pi*9 m^2', () {
      final f = repo.findFunction('circlearea') as DefinedFunction;
      final r = Quantity(3.0, Dimension({'m': 1}));
      final result = f.call([r], ctx);
      expect(result.value, closeTo(math.pi * 9.0, 1e-6));
      expect(result.dimension, equals(Dimension({'m': 2})));
    });

    test('tempC is registered as a DefinedFunction', () {
      expect(repo.findFunction('tempC'), isA<DefinedFunction>());
    });

    test('tempC has arity 1 and an inverse', () {
      final f = repo.findFunction('tempC') as DefinedFunction;
      expect(f.arity, 1);
      expect(f.hasInverse, isTrue);
    });

    test('tempC(0) returns 273.15 K', () {
      final f = repo.findFunction('tempC') as DefinedFunction;
      final result = f.call([Quantity.dimensionless(0.0)], ctx);
      expect(result.value, closeTo(273.15, 1e-6));
      expect(result.dimension, equals(Dimension({'K': 1})));
    });

    test('windchill is registered as a DefinedFunction', () {
      expect(repo.findFunction('windchill'), isA<DefinedFunction>());
    });

    test('windchill has arity 2 and no inverse', () {
      final f = repo.findFunction('windchill') as DefinedFunction;
      expect(f.arity, 2);
      expect(f.hasInverse, isFalse);
    });
  });

  group('Piecewise functions', () {
    test('gasmark is registered as a PiecewiseFunction', () {
      final f = repo.findFunction('gasmark');
      expect(f, isA<PiecewiseFunction>());
    });

    test('gasmark(5) returns correct value in kelvin', () {
      // From the GNU Units table: gasmark 5 -> 834.67 degR
      // degR = 5/9 K, so 834.67 * 5/9 ≈ 463.7055... K
      final f = repo.findFunction('gasmark') as PiecewiseFunction;
      final result = f.call([Quantity.dimensionless(5.0)]);
      expect(result.value, closeTo(834.67 * 5.0 / 9.0, 1e-3));
    });

    test('gasmark inverse of gasmark(5) returns 5', () {
      final f = repo.findFunction('gasmark') as PiecewiseFunction;
      final forward = f.call([Quantity.dimensionless(5.0)]);
      final inverse = f.callInverse([forward]);
      expect(inverse.value, closeTo(5.0, 1e-6));
      expect(inverse.dimension.isDimensionless, isTrue);
    });

    test('gasmark range quantity has degR dimension and SI factor', () {
      // degR = 5/9 K exactly
      final f = repo.findFunction('gasmark') as PiecewiseFunction;
      expect(
        f.range!.quantity!.dimension,
        equals(Dimension({'K': 1})),
      );
      expect(f.range!.quantity!.value, closeTo(5.0 / 9.0, 1e-10));
    });
  });

  group('Dimension labels', () {
    test(
      'every predefinedDimensionLabels key is in canonical primitive-unit form',
      () {
        // Each key in predefinedDimensionLabels is intended to be the
        // canonical representation of a dimension expressed in primitive units
        // (e.g. 'kg m^2 / s^2', not 'J').  To verify this we parse each key
        // as a unit expression, resolve the resulting quantity's dimension, and
        // check that canonicalRepresentation() round-trips back to the same
        // string.  A mismatch means the key uses a derived unit name or is
        // otherwise not in canonical form.
        final badKeys = <String>[];

        for (final key in predefinedDimensionLabels.keys) {
          try {
            final result = ExpressionParser(repo: repo).evaluate(key);
            if (result.dimension.canonicalRepresentation() != key) {
              badKeys.add(key);
            }
          } catch (_) {
            badKeys.add(key);
          }
        }

        badKeys.sort();
        expect(
          badKeys,
          isEmpty,
          reason:
              'These dimension label keys are not in canonical primitive-unit '
              'form (either they use a derived unit name, or '
              'canonicalRepresentation() does not round-trip): '
              '${badKeys.join(', ')}',
        );
      },
    );
  });

  group('Evaluation', () {
    test('all units evaluate without errors or circular definitions', () {
      final unexpectedFailures = <String>[];
      final unexpectedPasses = <String>[];

      for (final unit in repo.allUnits) {
        try {
          repo.resolveUnit(unit);
          if (_knownEvalFailures.contains(unit.id)) {
            unexpectedPasses.add(unit.id);
          }
        } catch (_) {
          if (!_knownEvalFailures.contains(unit.id)) {
            unexpectedFailures.add(unit.id);
          }
        }
      }

      expect(
        unexpectedFailures,
        isEmpty,
        reason:
            'Unexpected resolution failures — add to _knownEvalFailures '
            'or fix the unit definition',
      );
      expect(
        unexpectedPasses,
        isEmpty,
        reason: 'These units now resolve — remove them from _knownEvalFailures',
      );
    });
  });

  group('Unit list aliases', () {
    late UnitRepository repo;
    late ExpressionParser parser;

    setUpAll(() {
      repo = UnitRepository.withPredefinedUnits();
      parser = ExpressionParser(repo: repo);
    });

    test('all 15 predefined aliases are registered', () {
      const names = [
        'uswt',
        'hms',
        'time',
        'dms',
        'ftin',
        'ftin1',
        'ftin2',
        'ftin4',
        'ftin8',
        'ftin16',
        'ftin32',
        'ftin64',
        'inchfine',
        'by2',
        'usvol',
      ];
      for (final name in names) {
        expect(repo.findUnitList(name), isNotNull, reason: name);
      }
      expect(repo.allUnitLists, hasLength(names.length));
    });

    test('the continued usvol definition is complete', () {
      expect(repo.findUnitList('usvol')!.members, [
        'cup',
        '3|4 cup',
        '2|3 cup',
        '1|2 cup',
        '1|3 cup',
        '1|4 cup',
        'tbsp',
        'tsp',
        '1|2 tsp',
        '1|4 tsp',
        '1|8 tsp',
      ]);
    });

    test('every alias parses, evaluates, and is conformable', () {
      final dimensionlessIds = repo.dimensionlessIds;
      final problems = <String>[];
      for (final alias in repo.allUnitLists) {
        try {
          final node = parser.parseQuery(alias.id);
          if (node is! UnitListNode) {
            problems.add('${alias.id}: parsed as ${node.runtimeType}');
            continue;
          }
          final values = [
            for (final member in node.members)
              parser.evaluateNode(member.expression),
          ];
          for (var i = 1; i < values.length; i++) {
            if (!values[i].dimension.isConformableIgnoring(
              values.first.dimension,
              dimensionlessIds,
            )) {
              problems.add(
                '${alias.id}: "${node.members[i].text}" is not conformable '
                'with "${node.members.first.text}"',
              );
            }
          }
        } on Exception catch (e) {
          problems.add('${alias.id}: $e');
        }
      }
      expect(problems, isEmpty);
    });
  });
}
