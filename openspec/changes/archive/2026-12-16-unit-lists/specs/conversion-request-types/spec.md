## MODIFIED Requirements

### Requirement: parseQuery() is the general entry point on ExpressionParser

`ExpressionParser` SHALL expose `parseQuery(String input) → ASTNode`.  It
SHALL detect unit lists and bare identifiers in the following priority order,
then fall back to `parseExpression()`:

1. **Unit list**: a token stream containing a `SEMICOLON` token, or a bare
   identifier (optionally followed by one or two `SEMICOLON` tokens) that
   names a registered unit list alias → returns a `UnitListNode` (see the
   `unit-list-conversion` and `unit-list-aliases` capabilities).  The alias
   check compares the identifier token's exact text and runs before the
   checks below.
2. **Function name**: a bare identifier (optionally preceded by `~`) that
   resolves to a registered function, with or without a trailing `(` →
   returns `FunctionNameNode`.
3. **Unit or prefix+unit**: a bare identifier where `findUnitWithPrefix(name)`
   returns a `UnitMatch` with a non-null `unit` field → returns
   `DefinitionRequestNode(name)`.
4. **Bare prefix**: a bare identifier where `findPrefix(name)` returns a
   non-null `PrefixUnit` → returns `DefinitionRequestNode(name)`.
5. **Otherwise**: delegates to `parseExpression()` and returns the resulting
   `ExpressionNode`.

A "bare identifier" means the token stream consists of exactly one
`TokenType.identifier` token (plus EOF), with no preceding `~` for cases 3
and 4.  A trailing `LPAR` MAY optionally follow the identifier in case 2 only
(i.e. `IDENTIFIER LPAR EOF` or `INVERSE IDENTIFIER LPAR EOF`); the `LPAR` is
consumed and does not affect the returned node.  If no repository is present,
unit list aliases are not recognized, a token stream containing a `SEMICOLON`
is still parsed as a unit list, and all other inputs are delegated to
`parseExpression()`.

#### Scenario: parseQuery returns UnitListNode for a typed list

- **WHEN** `parseQuery("ft;in")` is called
- **THEN** the result is a `UnitListNode` with members `ft` and `in`

#### Scenario: parseQuery returns UnitListNode for a bare unit list alias

- **WHEN** `parseQuery("hms")` is called with a repository that has `hms`
  registered as a unit list alias
- **THEN** the result is a `UnitListNode` with alias name `hms` and mode plain

#### Scenario: Unit list alias takes priority over prefix splitting

- **WHEN** `parseQuery("ftin")` is called with a repository where `ftin` is a
  unit list alias and also splits into prefix `f` and unit `tin`
- **THEN** the result is a `UnitListNode` with alias name `ftin`

#### Scenario: parseQuery returns FunctionNameNode for a bare forward function name

- **WHEN** `parseQuery("tempC")` is called with a repository that has `tempC`
  registered as a function
- **THEN** the result is `FunctionNameNode("tempC", false)`

#### Scenario: parseQuery returns FunctionNameNode for a bare inverse function name

- **WHEN** `parseQuery("~tempC")` is called with a repository that has `tempC`
  registered as a function
- **THEN** the result is `FunctionNameNode("tempC", true)`

#### Scenario: parseQuery returns FunctionNameNode for a function name with trailing paren

- **WHEN** `parseQuery("tempC(")` is called with a repository that has `tempC`
  registered as a function
- **THEN** the result is `FunctionNameNode("tempC", false)`

#### Scenario: parseQuery returns FunctionNameNode for an inverse function name with trailing paren

- **WHEN** `parseQuery("~tempC(")` is called with a repository that has `tempC`
  registered as a function
- **THEN** the result is `FunctionNameNode("tempC", true)`

#### Scenario: parseQuery does not recognize a unit name with trailing paren as a function

- **WHEN** `parseQuery("km(")` is called with a repository where `km` is a
  unit but not a function
- **THEN** a `ParseException` is thrown

#### Scenario: parseQuery returns DefinitionRequestNode for a bare unit name

- **WHEN** `parseQuery("meter")` is called with a repository where `meter` is a
  unit but not a function
- **THEN** the result is `DefinitionRequestNode("meter")`

#### Scenario: parseQuery returns DefinitionRequestNode for a bare prefix+unit name

- **WHEN** `parseQuery("km")` is called with a repository where `km` splits into
  prefix `k` and unit `m`
- **THEN** the result is `DefinitionRequestNode("km")`

#### Scenario: parseQuery returns DefinitionRequestNode for a bare prefix alias

- **WHEN** `parseQuery("kilo")` is called with a repository where `kilo` is a
  prefix alias and no unit named `kilo` is registered
- **THEN** the result is `DefinitionRequestNode("kilo")`

#### Scenario: Function name takes priority over unit name in parseQuery

- **WHEN** `parseQuery("abs")` is called with a repository where `abs` is both
  a function and a unit
- **THEN** the result is `FunctionNameNode("abs", false)`

#### Scenario: Unit name takes priority over prefix name in parseQuery

- **WHEN** `parseQuery("M")` is called with a repository where `M` is both a
  unit name and a prefix name
- **THEN** the result is `DefinitionRequestNode("M")` (unit wins)

#### Scenario: parseQuery delegates non-unit, non-prefix, non-function input to parseExpression

- **WHEN** `parseQuery("5 km")` is called
- **THEN** the result is an `ExpressionNode` (same as `parseExpression("5 km")`)

#### Scenario: parseQuery without a repository delegates all input to parseExpression

- **WHEN** `parseQuery("meter")` is called with no repository
- **THEN** the result is a `UnitNode("meter")` (an `ExpressionNode`)
