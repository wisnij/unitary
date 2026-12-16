# Unit List Aliases

## Purpose

Defines unit list aliases: importing the `!unitlist` definitions from GNU
Units, registering and looking them up in the repository, and the rules for
using them.

## Requirements

### Requirement: UnitRepository stores and retrieves unit list aliases

`UnitRepository` SHALL store unit list aliases in a namespace separate from
units, prefixes, and functions.  It SHALL expose
`registerUnitList(UnitListAlias alias)` and
`findUnitList(String name) → UnitListAlias?`.  A `UnitListAlias` SHALL hold
an `id`, the `definition` source text, the list of member texts, and an
optional `description`.

`findUnitList` SHALL use exact lookup only: no prefix splitting, no plural
stripping, and no case folding.

#### Scenario: Registered alias is found by name

- **WHEN** an alias `ftin` with definition `ft;in;1|8 in` is registered
- **THEN** `findUnitList("ftin")` returns it, with members `ft`, `in`, and
  `1|8 in`

#### Scenario: No plural stripping

- **WHEN** `findUnitList("ftins")` is called and only `ftin` is registered
- **THEN** the result is null

#### Scenario: No prefix splitting

- **WHEN** `findUnitList("kftin")` is called and only `ftin` is registered
- **THEN** the result is null

### Requirement: Unit list alias names do not collide with other names

`registerUnitList` SHALL throw when the name is already registered as a unit
name or alias, a prefix name or alias, a function name or alias, or another
unit list alias.  `register`, `registerPrefix`, and `registerFunction` SHALL
throw when a name being registered is already a unit list alias.

#### Scenario: Alias colliding with a unit is rejected

- **WHEN** `registerUnitList` is called with the name `ft`
- **THEN** an error is thrown

#### Scenario: Unit colliding with an alias is rejected

- **WHEN** `ftin` is registered as a unit list alias and `register` is then
  called with a unit named `ftin`
- **THEN** an error is thrown

#### Scenario: Predefined names do not collide

- **WHEN** `UnitRepository.withPredefinedUnits()` is constructed
- **THEN** no collision error is thrown and all 15 predefined aliases are
  registered

### Requirement: Predefined unit list aliases are registered

`UnitRepository.withPredefinedUnits()` SHALL register every unit list alias
from the generated `predefined_units.dart`, after units, prefixes, and
functions, by calling a generated `registerUnitLists(UnitRepository repo)`
function.  Aliases SHALL NOT be evaluated at registration time.

#### Scenario: Predefined aliases are available

- **WHEN** `UnitRepository.withPredefinedUnits()` is constructed
- **THEN** `findUnitList` returns an alias for each of `uswt`, `hms`, `time`,
  `dms`, `ftin`, `ftin1`, `ftin2`, `ftin4`, `ftin8`, `ftin16`, `ftin32`,
  `ftin64`, `inchfine`, `by2`, and `usvol`

#### Scenario: Continued definition is complete

- **WHEN** the predefined alias `usvol` is looked up
- **THEN** its members are `cup`, `3|4 cup`, `2|3 cup`, `1|2 cup`, `1|3 cup`,
  `1|4 cup`, `tbsp`, `tsp`, `1|2 tsp`, `1|4 tsp`, and `1|8 tsp`

### Requirement: Every predefined alias is valid

A test sweep SHALL check that every predefined unit list alias parses as a
unit list, that every member evaluates, and that every member is conformable
with the first member.

#### Scenario: Sweep passes for all predefined aliases

- **WHEN** the sweep runs over the predefined repository
- **THEN** every alias passes, and a new invalid alias would fail the sweep

### Requirement: A unit list alias is used alone as a conversion target

A unit list alias SHALL be accepted in the "Convert to" field only alone,
optionally followed by a terminator of `;` or `;;`.  The alias SHALL behave
exactly like its definition typed out, with the terminator applied to it.
The name SHALL be recognized from the identifier token's exact text, before
trailing-digit exponent handling and prefix splitting, so names such as
`ftin` (otherwise femto + `tin`) and `ftin2` (otherwise `ftin^2`) resolve to
the alias.

#### Scenario: Alias is the same as its definition

- **WHEN** `evaluate("m", "ftin")` is called
- **THEN** the state is the same as for `evaluate("m", "ft;in;1|8 in")`:
  `= 3 ft + 3 in + 2.9606299 × 1|8 in`

#### Scenario: Alias with trailing semicolon

- **WHEN** `evaluate("m", "ftin;")` is called
- **THEN** the state is the same as for `evaluate("m", "ft;in;1|8 in;")`

#### Scenario: Alias with trailing double semicolon

- **WHEN** `evaluate("m", "ftin;;")` is called
- **THEN** the state is the same as for `evaluate("m", "ft;in;1|8 in;;")`

#### Scenario: Name with a trailing digit resolves to the alias

- **WHEN** `evaluate("m", "ftin2")` is called
- **THEN** the conversion uses the members `ft`, `in`, and `1|2 in`

### Requirement: A unit list alias cannot be combined with anything else

A unit list alias name SHALL NOT appear in a list with other members, nor
inside an expression.  Each case SHALL produce an error that says the alias
can only be used alone as a conversion target, rather than an unknown-unit
error.

#### Scenario: Alias in a list with other members

- **WHEN** `evaluate("m", "ftin;in")` is called
- **THEN** the state is `EvaluationError`

#### Scenario: Alias after other members

- **WHEN** `evaluate("m", "ft;ftin")` is called
- **THEN** the state is `EvaluationError`

#### Scenario: Alias inside an expression in the Convert-from field

- **WHEN** `evaluate("5 ftin", "m")` is called
- **THEN** the state is `EvaluationError` whose message says `ftin` can only
  be used alone as a conversion target

#### Scenario: Alias inside an expression in the Convert-to field

- **WHEN** `evaluate("m", "2 ftin")` is called
- **THEN** the state is `EvaluationError`

#### Scenario: Former parses of alias names now fail

- **WHEN** `parseExpression("ftin")` is evaluated
- **THEN** an error is thrown instead of returning femto-`tin`
