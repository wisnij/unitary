import 'package:flutter_test/flutter_test.dart';
import 'package:unitary/core/domain/models/function.dart';
import 'package:unitary/core/domain/models/quantity.dart';
import 'package:unitary/core/domain/models/unit.dart';
import 'package:unitary/core/domain/models/unit_list.dart';
import 'package:unitary/core/domain/models/unit_repository.dart';

// A minimal test function for collision tests.
class _TestFn extends UnitaryFunction {
  _TestFn(String id, {super.aliases}) : super(id: id, arity: 1);

  @override
  bool get hasInverse => false;

  @override
  List<String> get params => const ['x'];

  @override
  String? get definitionDisplay => null;

  @override
  String? get inverseDisplay => null;

  @override
  Quantity evaluate(List<Quantity> args, [Object? context]) => args[0];
}

UnitListAlias _alias(String id, String definition) =>
    UnitListAlias.fromDefinition(id, definition);

void main() {
  group('UnitListAlias', () {
    test('holds its id, definition, members, and description', () {
      const alias = UnitListAlias(
        id: 'hms',
        definition: 'hr;min;sec',
        members: ['hr', 'min', 'sec'],
        description: 'hours, minutes, seconds',
      );
      expect(alias.id, 'hms');
      expect(alias.definition, 'hr;min;sec');
      expect(alias.members, ['hr', 'min', 'sec']);
      expect(alias.description, 'hours, minutes, seconds');
    });

    test('description defaults to null', () {
      const alias = UnitListAlias(
        id: 'hms',
        definition: 'hr;min;sec',
        members: ['hr', 'min', 'sec'],
      );
      expect(alias.description, isNull);
    });

    test('fromDefinition splits the definition into trimmed members', () {
      final alias = UnitListAlias.fromDefinition('ftin', 'ft;in;1|8 in');
      expect(alias.id, 'ftin');
      expect(alias.definition, 'ft;in;1|8 in');
      expect(alias.members, ['ft', 'in', '1|8 in']);
    });

    test('fromDefinition trims whitespace around members', () {
      final alias = UnitListAlias.fromDefinition('x', 'ft ; in ;  1|8 in ');
      expect(alias.members, ['ft', 'in', '1|8 in']);
    });
  });

  group('UnitRepository.registerUnitList and findUnitList', () {
    late UnitRepository repo;

    setUp(() {
      repo = UnitRepository();
    });

    test('registered alias is found by name', () {
      repo.registerUnitList(_alias('ftin', 'ft;in;1|8 in'));
      final found = repo.findUnitList('ftin');
      expect(found, isNotNull);
      expect(found!.members, ['ft', 'in', '1|8 in']);
    });

    test('unknown name returns null', () {
      expect(repo.findUnitList('ftin'), isNull);
    });

    test('no plural stripping', () {
      repo.registerUnitList(_alias('ftin', 'ft;in;1|8 in'));
      expect(repo.findUnitList('ftins'), isNull);
    });

    test('no prefix splitting', () {
      repo.registerUnitList(_alias('ftin', 'ft;in;1|8 in'));
      expect(repo.findUnitList('kftin'), isNull);
    });

    test('no case folding', () {
      repo.registerUnitList(_alias('ftin', 'ft;in;1|8 in'));
      expect(repo.findUnitList('FTIN'), isNull);
    });

    test('allUnitLists lists every registered alias', () {
      repo.registerUnitList(_alias('ftin', 'ft;in;1|8 in'));
      repo.registerUnitList(_alias('hms', 'hr;min;sec'));
      expect(
        repo.allUnitLists.map((a) => a.id),
        unorderedEquals(['ftin', 'hms']),
      );
    });

    test('unit list aliases are not units', () {
      repo.registerUnitList(_alias('ftin', 'ft;in;1|8 in'));
      expect(repo.findUnit('ftin'), isNull);
      expect(repo.findFunction('ftin'), isNull);
    });
  });

  group('UnitRepository.registerUnitList collision detection', () {
    late UnitRepository repo;

    setUp(() {
      repo = UnitRepository();
    });

    test('throws when the name is a unit id', () {
      repo.register(const PrimitiveUnit(id: 'ft'));
      expect(
        () => repo.registerUnitList(_alias('ft', 'ft;in')),
        throwsA(isA<ArgumentError>()),
      );
    });

    test('throws when the name is a unit alias', () {
      repo.register(const PrimitiveUnit(id: 'foot', aliases: ['ft']));
      expect(
        () => repo.registerUnitList(_alias('ft', 'ft;in')),
        throwsA(isA<ArgumentError>()),
      );
    });

    test('throws when the name is a prefix id', () {
      repo.registerPrefix(const PrefixUnit(id: 'kilo', expression: '1000'));
      expect(
        () => repo.registerUnitList(_alias('kilo', 'ft;in')),
        throwsA(isA<ArgumentError>()),
      );
    });

    test('throws when the name is a prefix alias', () {
      repo.registerPrefix(
        const PrefixUnit(id: 'kilo', aliases: ['k'], expression: '1000'),
      );
      expect(
        () => repo.registerUnitList(_alias('k', 'ft;in')),
        throwsA(isA<ArgumentError>()),
      );
    });

    test('throws when the name is a function id', () {
      repo.registerFunction(_TestFn('tempF'));
      expect(
        () => repo.registerUnitList(_alias('tempF', 'ft;in')),
        throwsA(isA<ArgumentError>()),
      );
    });

    test('throws when the name is a function alias', () {
      repo.registerFunction(_TestFn('tempF', aliases: ['fahrenheit']));
      expect(
        () => repo.registerUnitList(_alias('fahrenheit', 'ft;in')),
        throwsA(isA<ArgumentError>()),
      );
    });

    test('throws when the name is another unit list', () {
      repo.registerUnitList(_alias('ftin', 'ft;in'));
      expect(
        () => repo.registerUnitList(_alias('ftin', 'yd;ft')),
        throwsA(isA<ArgumentError>()),
      );
    });
  });

  group('Other registrations collide with unit lists', () {
    late UnitRepository repo;

    setUp(() {
      repo = UnitRepository();
      repo.registerUnitList(_alias('ftin', 'ft;in;1|8 in'));
    });

    test('register throws for a unit id that is a unit list', () {
      expect(
        () => repo.register(const PrimitiveUnit(id: 'ftin')),
        throwsA(isA<ArgumentError>()),
      );
    });

    test('register throws for a unit alias that is a unit list', () {
      expect(
        () => repo.register(const PrimitiveUnit(id: 'x', aliases: ['ftin'])),
        throwsA(isA<ArgumentError>()),
      );
    });

    test('registerPrefix throws for a prefix name that is a unit list', () {
      expect(
        () => repo.registerPrefix(
          const PrefixUnit(id: 'p', aliases: ['ftin'], expression: '2'),
        ),
        throwsA(isA<ArgumentError>()),
      );
    });

    test('registerFunction throws for a function name that is a unit list', () {
      expect(
        () => repo.registerFunction(_TestFn('ftin')),
        throwsA(isA<ArgumentError>()),
      );
    });

    test(
      'registerFunction throws for a function alias that is a unit list',
      () {
        expect(
          () => repo.registerFunction(_TestFn('f', aliases: ['ftin'])),
          throwsA(isA<ArgumentError>()),
        );
      },
    );
  });
}
