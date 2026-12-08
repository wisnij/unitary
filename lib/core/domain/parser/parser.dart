import 'dart:math' as math;

import '../errors.dart';
import '../models/unit.dart';
import '../models/unit_list.dart';
import '../models/unit_repository.dart';
import 'ast.dart';
import 'lexer.dart';
import 'token.dart';

/// Recursive descent parser that builds an AST from a token list.
///
/// Grammar (lowest to highest precedence):
///
/// ```
/// expression  = sum / DIVIDE listProduct
/// sum         = opProduct ( (PLUS / MINUS) opProduct )*
/// opProduct   = listProduct ( (TIMES / DIVIDE) listProduct )*
/// listProduct = unary power*
/// unary       = ( PLUS / MINUS )? power
/// power       = primary ( EXPONENT unary )*  [folded right-to-left]
/// primary     = numexpr / LPAR expression RPAR / function / unit
/// numexpr     = NUMBER ( DIVIDENUM NUMBER )*
/// function    = INVERSE? IDENTIFIER LPAR arguments RPAR  [if known builtin function]
/// unit        = IDENTIFIER                               [fallback if not function]
/// arguments   = expression ( COMMA expression )*
/// ```
///
/// Implicit multiplication is handled at the `listProduct` level, giving it
/// higher precedence than explicit `*` and `/`. This means `5 m / 2 s` parses
/// as `(5*m) / (2*s)`.
class Parser {
  final List<Token> _tokens;
  final UnitRepository? _repo;
  int _current = 0;

  Parser(this._tokens, {UnitRepository? repo}) : _repo = repo;

  /// Parses the token list as an expression and returns the root
  /// [ExpressionNode].
  ExpressionNode parseExpression() {
    for (final token in _tokens) {
      if (token.type == TokenType.semicolon) {
        throw ParseException(
          'Unit lists are only allowed as a conversion target',
          line: token.line,
          column: token.column,
        );
      }
    }
    final node = _expression();
    if (!_isAtEnd()) {
      final token = _peek();
      throw ParseException(
        'Expected end of expression',
        line: token.line,
        column: token.column,
      );
    }
    return node;
  }

  /// Parses the token list as a query: a unit list, a bare function, unit,
  /// or prefix name, or an expression.
  ///
  /// Returns a [UnitListNode] when the tokens contain a `;`, or are a lone
  /// unit list alias name optionally followed by `;` or `;;`.  Returns a
  /// [FunctionNameNode] when the tokens represent a bare known-function name
  /// (optionally preceded by `~` and/or followed by `(`), and a
  /// [DefinitionRequestNode] for a bare unit, prefix+unit, or prefix name.
  /// Otherwise delegates to [parseExpression].
  ///
  /// If no repository is present, unit list aliases and bare names are not
  /// recognized: a token stream containing `;` is still parsed as a unit
  /// list, and all other inputs are delegated to [parseExpression].
  ///
  /// ```
  /// query      = unitList / INVERSE? FUNCTION_NAME LPAR? / expression
  /// unitList   = UNIT_LIST_ALIAS terminator?
  ///            / member ( SEMICOLON member )* terminator
  ///            / member ( SEMICOLON member )+
  /// terminator = SEMICOLON / SEMICOLON SEMICOLON
  /// member     = expression
  /// ```
  ASTNode parseQuery() {
    if (_tokens.any((t) => t.type == TokenType.semicolon)) {
      return _unitList();
    }

    if (_repo != null) {
      final significant = _tokens
          .where((t) => t.type != TokenType.eof)
          .toList();

      // Bare unit list alias name.  Checked first, by the identifier's exact
      // text, so that alias names win over prefix splitting (`ftin` would
      // otherwise be femto + tin) and trailing-digit exponents (`ftin2`).
      if (significant.length == 1 &&
          significant[0].type == TokenType.identifier) {
        final alias = _repo.findUnitList(significant[0].literal as String);
        if (alias != null) {
          return _aliasList(alias, UnitListMode.plain);
        }
      }

      // Bare function name: exactly one identifier that is a known function,
      // optionally followed by a single LPAR (e.g. auto-completed "tempC(").
      if ((significant.length == 1 ||
              (significant.length == 2 &&
                  significant[1].type == TokenType.leftParen)) &&
          significant[0].type == TokenType.identifier) {
        final name = significant[0].literal as String;
        if (_repo.findFunction(name) != null) {
          return FunctionNameNode(name, inverse: false);
        }
      }

      // ~funcName or ~funcName(: inverse token followed by one known-function
      // identifier, optionally followed by a single LPAR.
      if ((significant.length == 2 ||
              (significant.length == 3 &&
                  significant[2].type == TokenType.leftParen)) &&
          significant[0].type == TokenType.inverse &&
          significant[1].type == TokenType.identifier) {
        final name = significant[1].literal as String;
        if (_repo.findFunction(name) != null) {
          return FunctionNameNode(name, inverse: true);
        }
      }

      // Bare unit or prefix+unit name: exactly one identifier that resolves
      // to a known unit (with or without a prefix).
      if (significant.length == 1 &&
          significant[0].type == TokenType.identifier) {
        final name = significant[0].literal as String;
        final match = _repo.findUnitWithPrefix(name);
        if (match.prefix != null ||
            (match.unit != null && match.unit is! PrefixUnit)) {
          return DefinitionRequestNode(name);
        }
        // Bare prefix name with no following unit.
        if (_repo.findPrefix(name) != null) {
          return DefinitionRequestNode(name);
        }
      }
    }

    return parseExpression();
  }

  // -- Unit lists --

  /// Parses the whole token list as a unit list.  The tokens contain at
  /// least one `;`.
  UnitListNode _unitList() {
    // Split the significant tokens into segments at each semicolon.
    // Segment i (other than the last) is followed by semicolons[i].
    final segments = <List<Token>>[[]];
    final semicolons = <Token>[];
    for (final token in _tokens) {
      if (token.type == TokenType.eof) {
        break;
      }
      if (token.type == TokenType.semicolon) {
        semicolons.add(token);
        segments.add([]);
      } else {
        segments.last.add(token);
      }
    }

    // Trailing empty segments form the terminator.  The first segment is
    // never part of it, so `;` alone reports an empty member.
    var trailing = 0;
    while (trailing < segments.length - 1 &&
        segments[segments.length - 1 - trailing].isEmpty) {
      trailing++;
    }
    final memberCount = segments.length - trailing;
    if (trailing > 2) {
      final extra = semicolons[memberCount + 1];
      throw ParseException(
        'Too many trailing semicolons: a unit list ends with at most two',
        line: extra.line,
        column: extra.column,
      );
    }
    final mode = switch (trailing) {
      0 => UnitListMode.plain,
      1 => UnitListMode.repeatLast,
      _ => UnitListMode.roundDown,
    };

    for (var i = 0; i < memberCount; i++) {
      if (segments[i].isEmpty) {
        final semicolon = semicolons[i];
        throw ParseException(
          'Empty unit list member',
          line: semicolon.line,
          column: semicolon.column,
        );
      }
    }

    // A lone alias with a terminator: `ftin;` or `ftin;;`.
    if (memberCount == 1 &&
        segments[0].length == 1 &&
        segments[0][0].type == TokenType.identifier) {
      final alias = _repo?.findUnitList(segments[0][0].literal as String);
      if (alias != null) {
        return _aliasList(alias, mode);
      }
    }

    final members = <UnitListMember>[];
    for (var i = 0; i < memberCount; i++) {
      final end = i < semicolons.length ? semicolons[i] : _tokens.last;
      members.add(_member(segments[i], end));
    }
    return UnitListNode(members, mode: mode);
  }

  /// Parses one unit list member from its [tokens].  [end] is the token
  /// that follows the member (a semicolon or EOF), used to position the
  /// member's own end of input.
  UnitListMember _member(List<Token> tokens, Token end) {
    final first = tokens.first;
    final isBareFunctionName =
        (tokens.length == 1 &&
            first.type == TokenType.identifier &&
            _repo?.findFunction(first.literal as String) != null) ||
        (tokens.length == 2 &&
            first.type == TokenType.inverse &&
            tokens[1].type == TokenType.identifier &&
            _repo?.findFunction(tokens[1].literal as String) != null);
    if (isBareFunctionName) {
      final name = tokens.last.literal as String;
      throw ParseException(
        'Function name "$name" is not a valid unit list member; '
        'call it with an argument, as in $name(1)',
        line: first.line,
        column: first.column,
      );
    }

    final memberTokens = [
      ...tokens,
      Token(
        TokenType.eof,
        '',
        null,
        end.line,
        end.column,
        offset: end.offset,
      ),
    ];
    final expression = Parser(memberTokens, repo: _repo).parseExpression();
    return UnitListMember(_sourceText(tokens), expression);
  }

  /// Reconstructs the source text spanned by [tokens], from the start of the
  /// first to the end of the last.  The lexer skips only whitespace between
  /// tokens, so each gap is written as the same number of spaces.
  static String _sourceText(List<Token> tokens) {
    final buffer = StringBuffer(tokens.first.lexeme);
    for (var i = 1; i < tokens.length; i++) {
      final previous = tokens[i - 1];
      final gap = tokens[i].offset - (previous.offset + previous.lexeme.length);
      buffer
        ..write(' ' * gap)
        ..write(tokens[i].lexeme);
    }
    return buffer.toString();
  }

  /// Builds the unit list for [alias] with the given [mode], parsing each of
  /// the alias's member texts as an expression.
  UnitListNode _aliasList(UnitListAlias alias, UnitListMode mode) {
    final members = [
      for (final text in alias.members)
        UnitListMember(
          text,
          Parser(Lexer(text).scanTokens(), repo: _repo).parseExpression(),
        ),
    ];
    return UnitListNode(members, mode: mode, aliasName: alias.id);
  }

  // -- Grammar rules (lowest to highest precedence) --

  /// ```
  /// expression = sum / DIVIDE listProduct
  /// ```
  ///
  /// Leading `/` creates a reciprocal (1/x).
  ExpressionNode _expression() {
    if (_match(TokenType.divide)) {
      final operand = _listProduct();
      return BinaryOpNode(const NumberNode(1.0), TokenType.divide, operand);
    }
    return _sum();
  }

  /// ```
  /// sum = opProduct ( (PLUS / MINUS) opProduct )*
  /// ```
  ExpressionNode _sum() {
    var left = _opProduct();

    while (_match(TokenType.plus) || _match(TokenType.minus)) {
      final op = _previous().type;
      final right = _opProduct();
      left = BinaryOpNode(left, op, right);
    }

    return left;
  }

  /// ```
  /// opProduct = listProduct ( (TIMES / DIVIDE) listProduct )*
  /// ```
  ExpressionNode _opProduct() {
    var left = _listProduct();

    while (_match(TokenType.times) || _match(TokenType.divide)) {
      final op = _previous().type;
      final right = _listProduct();
      left = BinaryOpNode(left, op, right);
    }

    return left;
  }

  /// ```
  /// listProduct = unary power*
  /// ```
  ///
  /// Implicit multiplication: after parsing `unary`, continue collecting
  /// `power` terms while the current token can start an implicit multiply.
  /// Only the first term can have a leading unary operator, so any + or - seen
  /// after that ends the list and starts the next term in a sum.
  ExpressionNode _listProduct() {
    var left = _unary();

    while (_startsImplicitMultiply()) {
      final right = _power();
      left = BinaryOpNode(left, TokenType.times, right);
    }

    return left;
  }

  /// Check if current token can start a power (for implicit multiply).
  bool _startsImplicitMultiply() {
    return _check(TokenType.number) ||
        _check(TokenType.identifier) ||
        _check(TokenType.leftParen) ||
        _check(TokenType.inverse);
  }

  /// ```
  /// unary = ( PLUS / MINUS )? power
  /// ```
  ExpressionNode _unary() {
    if (_match(TokenType.plus) || _match(TokenType.minus)) {
      final op = _previous().type;
      final operand = _power();
      return UnaryOpNode(op, operand);
    }
    return _power();
  }

  /// ```
  /// power = primary ( EXPONENT unary )*  [folded right-to-left]
  /// ```
  ///
  /// Right-associative: `2^3^4` = `2^(3^4)`.
  ExpressionNode _power() {
    final operands = <ExpressionNode>[_primary()];

    while (_match(TokenType.exponent)) {
      operands.add(_unary());
    }

    // Fold right-to-left
    var result = operands.last;
    for (var i = operands.length - 2; i >= 0; i--) {
      result = BinaryOpNode(operands[i], TokenType.exponent, result);
    }

    return result;
  }

  /// ```
  /// primary = numexpr / LPAR expression RPAR / function / unit
  /// ```
  ExpressionNode _primary() {
    if (_check(TokenType.number)) {
      return _numexpr();
    }

    if (_match(TokenType.leftParen)) {
      final expr = _expression();
      _consume(TokenType.rightParen, "Expected ')' after expression");
      return expr;
    }

    if (_check(TokenType.identifier)) {
      return _identifierOrFunction();
    }

    if (_check(TokenType.inverse)) {
      return _inverseFunction();
    }

    final token = _peek();
    throw ParseException(
      'Unexpected token: ${token.type == TokenType.eof ? '<end of input>' : token.lexeme}',
      line: token.line,
      column: token.column,
    );
  }

  /// ```
  /// numexpr = NUMBER ( DIVIDENUM NUMBER )*
  /// ```
  ///
  /// Both operands of `|` must be bare NUMBER literals.
  ExpressionNode _numexpr() {
    final numberToken = _advance();
    var left = NumberNode(numberToken.literal as double) as ExpressionNode;

    while (_match(TokenType.divideNum)) {
      final opToken = _previous();
      if (!_check(TokenType.number)) {
        throw ParseException(
          "Right operand of '|' must be a numeric literal",
          line: opToken.line,
          column: opToken.column,
        );
      }
      final rightToken = _advance();
      final right = NumberNode(rightToken.literal as double);
      left = BinaryOpNode(left, TokenType.divideNum, right);
    }

    return left;
  }

  /// ```
  /// inverseFunction = INVERSE IDENTIFIER LPAR arguments RPAR
  /// ```
  ///
  /// Parses `~name(args)` as a [FunctionCallNode] with `inverse: true`.
  /// Throws [ParseException] if `~` is not followed by a known function call.
  ExpressionNode _inverseFunction() {
    final inverseTok = _advance(); // consume '~'
    if (!_check(TokenType.identifier)) {
      throw ParseException(
        'Expected function name after "~"',
        line: inverseTok.line,
        column: inverseTok.column,
      );
    }
    final token = _advance();
    final name = token.literal as String;
    if (_repo?.findFunction(name) == null || !_check(TokenType.leftParen)) {
      throw ParseException(
        '"~" must be followed by a known function call: ~$name(...)',
        line: token.line,
        column: token.column,
      );
    }
    _advance(); // consume '('
    if (_check(TokenType.rightParen)) {
      throw ParseException(
        "Function '$name' requires at least one argument",
        line: token.line,
        column: token.column,
      );
    }
    final args = _arguments();
    _consume(TokenType.rightParen, "Expected ')' after function arguments");
    return FunctionCallNode(name, args, inverse: true);
  }

  /// ```
  /// function = IDENTIFIER LPAR arguments RPAR  [if known builtin function]
  /// unit     = IDENTIFIER                      [fallback if not function]
  /// ```
  ///
  /// If the identifier is a known builtin function AND followed by `(`,
  /// parse as function call. Otherwise, treat as unit (which may still
  /// be followed by `(` for implicit multiplication).
  ExpressionNode _identifierOrFunction() {
    final token = _advance();
    final name = token.literal as String;

    // A unit list alias name is matched exactly, before the log-base,
    // function, and trailing-digit handling below, so that `ftin2` is the
    // alias rather than `ftin^2`.
    if (_repo?.findUnitList(name) != null) {
      throw ParseException(
        'Unit list "$name" can only be used alone as a conversion target',
        line: token.line,
        column: token.column,
      );
    }

    // logB(x) shorthand: log followed by an integer suffix ≥ 2 means log-base-B.
    // Must be checked before the function-registry lookup (to avoid treating
    // log2 as a unit) and before the trailing-digit-exponent check (which would
    // otherwise turn log2 into log^2).
    //
    // Desugars to: ln(x) / ln(B)  →  BinaryOpNode(FunctionCallNode("ln", [x]),
    //                                              divide, NumberNode(math.log(B)))
    if (_check(TokenType.leftParen)) {
      final logBase = _parseLogBase(name);
      if (logBase != null) {
        _advance(); // consume '('
        if (_check(TokenType.rightParen)) {
          throw ParseException(
            "Function '$name' requires exactly one argument",
            line: token.line,
            column: token.column,
          );
        }
        final args = _arguments();
        _consume(TokenType.rightParen, "Expected ')' after function arguments");
        if (args.length != 1) {
          throw ParseException(
            "Function '$name' requires exactly one argument",
            line: token.line,
            column: token.column,
          );
        }
        return BinaryOpNode(
          FunctionCallNode('ln', args),
          TokenType.divide,
          NumberNode(math.log(logBase)),
        );
      }
    }

    // Check for registered functions first.
    if (_check(TokenType.leftParen) && _repo?.findFunction(name) != null) {
      _advance(); // consume '('

      // Require at least one argument (zero-arg calls not allowed)
      if (_check(TokenType.rightParen)) {
        throw ParseException(
          "Function '$name' requires at least one argument",
          line: token.line,
          column: token.column,
        );
      }

      final args = _arguments();
      _consume(TokenType.rightParen, "Expected ')' after function arguments");
      return FunctionCallNode(name, args);
    }

    // Trailing-digit exponent shorthand: m2 = m^2, centimeters3 = centimeters^3.
    //
    // Rules (applied only when the trailing digit run is not preceded by '_'):
    //   - Single trailing digit 2–9 → exponent (m2 → m^2)
    //   - Trailing run ending in 0 or 1 → part of identifier (k1250, y1 are names)
    //   - Multiple trailing digits ending in 2–9 → ParseException (u235 is invalid)
    //
    // Digits preceded by '_' are always part of the identifier (m_2, u_235).
    // Digits not at the end are always part of the identifier (m2s → identifier m2s).
    var digitStart = name.length;
    while (digitStart > 0 && _isAsciiDigit(name.codeUnitAt(digitStart - 1))) {
      digitStart--;
    }
    if (digitStart < name.length) {
      final precededByUnderscore =
          digitStart > 0 && name[digitStart - 1] == '_';
      if (!precededByUnderscore) {
        final lastDigit = name[name.length - 1];
        if (!['0', '1'].contains(lastDigit)) {
          // Last digit is '2'–'9': exponent shorthand or error.
          final trailingRun = name.substring(digitStart);
          if (trailingRun.length == 1) {
            final baseName = name.substring(0, digitStart);
            return BinaryOpNode(
              UnitNode(baseName),
              TokenType.exponent,
              NumberNode(double.parse(trailingRun)),
            );
          } else {
            throw ParseException(
              'Unit name "$name" contains bare digits not ending in 0 or 1; '
              'use an underscore for numeric suffixes (e.g., u_235)',
              line: token.line,
              column: token.column + digitStart,
            );
          }
        }
        // Last digit is '0' or '1': treated as part of the identifier name.
      }
      // Digits preceded by '_': always part of the identifier name.
    }

    return UnitNode(name);
  }

  /// ```
  /// arguments = expression ( COMMA expression )*
  /// ```
  List<ExpressionNode> _arguments() {
    final args = <ExpressionNode>[_expression()];
    while (_match(TokenType.comma)) {
      args.add(_expression());
    }
    return args;
  }

  // -- Token navigation helpers --

  bool _match(TokenType type) {
    if (_check(type)) {
      _advance();
      return true;
    }
    return false;
  }

  bool _check(TokenType type) {
    if (_isAtEnd()) {
      return false;
    }
    return _peek().type == type;
  }

  Token _advance() {
    if (!_isAtEnd()) {
      _current++;
    }
    return _previous();
  }

  Token _peek() => _tokens[_current];

  Token _previous() => _tokens[_current - 1];

  bool _isAtEnd() => _peek().type == TokenType.eof;

  Token _consume(TokenType type, String message) {
    if (_check(type)) {
      return _advance();
    }

    final token = _peek();
    throw ParseException(message, line: token.line, column: token.column);
  }

  bool _isAsciiDigit(int codeUnit) => codeUnit >= 48 && codeUnit <= 57;

  /// If [name] matches `log<digits>` where the digit suffix represents an
  /// integer ≥ 2, returns that integer.  Otherwise returns null.
  ///
  /// Bases 0 and 1 return null (suffix ends in 0 or 1 — treated as part of
  /// the identifier by existing trailing-digit rules).
  int? _parseLogBase(String name) {
    if (!name.startsWith('log')) {
      return null;
    }
    final suffix = name.substring(3);
    if (suffix.isEmpty) {
      return null;
    }
    for (var i = 0; i < suffix.length; i++) {
      if (!_isAsciiDigit(suffix.codeUnitAt(i))) {
        return null;
      }
    }
    final base = int.tryParse(suffix);
    if (base == null || base < 2) {
      return null;
    }
    return base;
  }
}
