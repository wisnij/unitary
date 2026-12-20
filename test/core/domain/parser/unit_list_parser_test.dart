import 'package:flutter_test/flutter_test.dart';
import 'package:unitary/core/domain/errors.dart';
import 'package:unitary/core/domain/models/unit_list.dart';
import 'package:unitary/core/domain/models/unit_repository.dart';
import 'package:unitary/core/domain/parser/ast.dart';
import 'package:unitary/core/domain/parser/expression_parser.dart';

/// Registers [id] as a unit list alias unless the predefined data already
/// provides it.
void _ensureAlias(UnitRepository repo, String id, String definition) {
  if (repo.findUnitList(id) == null) {
    repo.registerUnitList(UnitListAlias.fromDefinition(id, definition));
  }
}

Matcher _parseErrorContaining(String text) => throwsA(
  isA<ParseException>().having((e) => e.message, 'message', contains(text)),
);

void main() {
  late UnitRepository repo;
  late ExpressionParser parser;

  setUp(() {
    repo = UnitRepository.withPredefinedUnits();
    _ensureAlias(repo, 'ftin', 'ft;in;1|8 in');
    _ensureAlias(repo, 'ftin2', 'ft;in;1|2 in');
    _ensureAlias(repo, 'hms', 'hr;min;sec');
    parser = ExpressionParser(repo: repo);
  });

  UnitListNode parseList(String input) {
    final node = parser.parseQuery(input);
    expect(node, isA<UnitListNode>());
    return node as UnitListNode;
  }

  List<String> texts(UnitListNode node) => [
    for (final m in node.members) m.text,
  ];

  group('Unit list parsing: modes', () {
    test('plain list', () {
      final node = parseList('ft;in;1|8in');
      expect(texts(node), ['ft', 'in', '1|8in']);
      expect(node.mode, UnitListMode.plain);
      expect(node.aliasName, isNull);
    });

    test('trailing semicolon gives repeat-last mode', () {
      final node = parseList('ft;in;1|8in;');
      expect(texts(node), ['ft', 'in', '1|8in']);
      expect(node.mode, UnitListMode.repeatLast);
    });

    test('trailing double semicolon gives round-down mode', () {
      final node = parseList('ft;in;1|8in;;');
      expect(texts(node), ['ft', 'in', '1|8in']);
      expect(node.mode, UnitListMode.roundDown);
    });

    test('single member with a terminator is a list', () {
      final node = parseList('in;');
      expect(texts(node), ['in']);
      expect(node.mode, UnitListMode.repeatLast);
    });

    test('single member with a double terminator is a list', () {
      final node = parseList('in;;');
      expect(texts(node), ['in']);
      expect(node.mode, UnitListMode.roundDown);
    });
  });

  group('Unit list parsing: members', () {
    test('member text keeps the user spacing, trimmed', () {
      final node = parseList('ft; in ;1|8 in');
      expect(texts(node), ['ft', 'in', '1|8 in']);
    });

    test('member text keeps internal spacing', () {
      final node = parseList('  2  ft ;in');
      expect(texts(node), ['2  ft', 'in']);
    });

    test('each member is parsed as an expression', () {
      final node = parseList('ft;1|8 in');
      expect(node.members[0].expression, isA<UnitNode>());
      expect(node.members[1].expression, isA<BinaryOpNode>());
    });

    test('function call member is accepted', () {
      final node = parseList('tempF(60);K');
      expect(node.members[0].expression, isA<FunctionCallNode>());
      expect(texts(node), ['tempF(60)', 'K']);
    });
  });

  group('Unit list parsing: errors', () {
    test('empty member in the middle is rejected', () {
      expect(
        () => parser.parseQuery('ft;;in'),
        _parseErrorContaining('Empty unit list member'),
      );
    });

    test('empty first member is rejected', () {
      expect(
        () => parser.parseQuery(';ft'),
        _parseErrorContaining('Empty unit list member'),
      );
    });

    test('lone semicolons are rejected', () {
      expect(() => parser.parseQuery(';'), throwsA(isA<ParseException>()));
      expect(() => parser.parseQuery(';;'), throwsA(isA<ParseException>()));
    });

    test('more than two trailing semicolons are rejected', () {
      expect(
        () => parser.parseQuery('ft;in;;;'),
        _parseErrorContaining('trailing'),
      );
    });

    test('too many trailing semicolons reports the third one', () {
      try {
        parser.parseQuery('ft;in;;;');
        fail('Should have thrown');
      } on ParseException catch (e) {
        expect(e.column, 8);
      }
    });

    test('bare function name member is rejected', () {
      expect(
        () => parser.parseQuery('tempF;K'),
        _parseErrorContaining('tempF'),
      );
    });

    test('bare inverse function name member is rejected', () {
      expect(
        () => parser.parseQuery('~tempF;K'),
        throwsA(isA<ParseException>()),
      );
    });

    test('alias combined with other members is rejected', () {
      expect(
        () => parser.parseQuery('ftin;in'),
        _parseErrorContaining('can only be used alone'),
      );
    });

    test('alias after other members is rejected', () {
      expect(
        () => parser.parseQuery('ft;ftin'),
        _parseErrorContaining('can only be used alone'),
      );
    });

    test('error position refers to the full text', () {
      try {
        parser.parseQuery('ft;in;1|8 xx(');
        fail('Should have thrown');
      } on ParseException catch (e) {
        expect(e.column, greaterThanOrEqualTo(7));
        expect(e.column, lessThanOrEqualTo(14));
      }
    });

    test('empty member error points at its semicolon', () {
      try {
        parser.parseQuery('ft;;in');
        fail('Should have thrown');
      } on ParseException catch (e) {
        expect(e.column, 4);
      }
    });
  });

  group('parseQuery: unit list aliases', () {
    test('a lone alias is a plain unit list', () {
      final node = parseList('hms');
      expect(node.aliasName, 'hms');
      expect(node.mode, UnitListMode.plain);
      expect(texts(node), ['hr', 'min', 'sec']);
    });

    test('an alias with a trailing semicolon', () {
      final node = parseList('ftin;');
      expect(node.aliasName, 'ftin');
      expect(node.mode, UnitListMode.repeatLast);
      expect(texts(node), ['ft', 'in', '1|8 in']);
    });

    test('an alias with a trailing double semicolon', () {
      final node = parseList('ftin;;');
      expect(node.aliasName, 'ftin');
      expect(node.mode, UnitListMode.roundDown);
    });

    test('an alias with three trailing semicolons is rejected', () {
      expect(
        () => parser.parseQuery('ftin;;;'),
        _parseErrorContaining('trailing'),
      );
    });

    test('alias takes priority over prefix splitting', () {
      // Without the alias, `ftin` is femto + tin.
      expect(repo.findUnitWithPrefix('ftin').prefix, isNotNull);
      final node = parseList('ftin');
      expect(node.aliasName, 'ftin');
    });

    test('alias takes priority over trailing-digit exponents', () {
      final node = parseList('ftin2');
      expect(node.aliasName, 'ftin2');
      expect(texts(node), ['ft', 'in', '1|2 in']);
    });

    test('typed list without a repository alias is not an alias', () {
      final node = parseList('ft;in');
      expect(node.aliasName, isNull);
    });
  });

  group('parseExpression: unit lists are rejected', () {
    test('a semicolon is only allowed in a conversion target', () {
      expect(
        () => parser.parseExpression('ft;in'),
        _parseErrorContaining('only allowed as a conversion target'),
      );
    });

    test('a trailing semicolon is rejected in an expression', () {
      expect(
        () => parser.parseExpression('ft;'),
        _parseErrorContaining('only allowed as a conversion target'),
      );
    });

    test('an alias inside an expression is rejected', () {
      expect(
        () => parser.parseExpression('5 ftin'),
        _parseErrorContaining('can only be used alone'),
      );
    });

    test('a lone alias in parseExpression is rejected', () {
      expect(
        () => parser.parseExpression('ftin'),
        _parseErrorContaining('can only be used alone'),
      );
    });

    test('an alias with trailing digits in an expression is rejected', () {
      expect(
        () => parser.parseExpression('ftin2'),
        _parseErrorContaining('can only be used alone'),
      );
    });

    test('femtotin still parses', () {
      expect(parser.evaluate('femtotin').value, greaterThan(0));
    });
  });
}
