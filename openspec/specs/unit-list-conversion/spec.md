# Unit List Conversion

## Purpose

Defines unit lists in the freeform "Convert to" field: their syntax, the
algorithm that breaks a value down into whole-number parts (remainder modes,
zero tolerance, sign handling), result formatting, and the freeform result
and definition states.

## Requirements

### Requirement: The lexer emits a SEMICOLON token

The lexer SHALL emit a `TokenType.semicolon` token for each `;` character.
The token SHALL record its line and column like every other token.

#### Scenario: Semicolons are tokenized

- **WHEN** the input `ft;in` is lexed
- **THEN** three tokens are produced before EOF: identifier `ft`, semicolon,
  identifier `in`

#### Scenario: Adjacent semicolons are separate tokens

- **WHEN** the input `in;;` is lexed
- **THEN** the tokens are identifier `in`, semicolon, semicolon, EOF

### Requirement: Unit list syntax

A unit list SHALL be written as one or more unit expressions (its *members*)
separated by `;`, optionally followed by a *terminator* of `;` or `;;`.  A
token stream SHALL be parsed as a unit list when it contains at least one
`SEMICOLON` token, or when it consists of a single identifier that names a
unit list alias (see the `unit-list-aliases` capability).

The parsed list SHALL record a *mode*:

- **plain**: no terminator.
- **repeat-last**: a single trailing `;`.
- **round-down**: a trailing `;;`.

Each member SHALL be parsed as an ordinary expression.  A member MAY contain
function calls (e.g. `tempF(60)`).  Each member SHALL keep its source text,
with surrounding whitespace trimmed and internal spacing preserved, for
display.

The following SHALL be parse errors:

- an empty member that is not part of the terminator (e.g. `ft;;in`, `;ft`)
- more than two trailing semicolons (e.g. `ft;in;;;`)
- a member that is a bare function name, with or without `~` (e.g. `tempF;K`)
- a member that names a unit list alias, when the list has more than one
  member (e.g. `ftin;in`, `ft;ftin`)

#### Scenario: Plain list

- **WHEN** `ft;in;1|8in` is parsed as a query
- **THEN** the result is a unit list with members `ft`, `in`, `1|8in` and mode
  plain

#### Scenario: Trailing semicolon gives repeat-last mode

- **WHEN** `ft;in;1|8in;` is parsed as a query
- **THEN** the result is a unit list with members `ft`, `in`, `1|8in` and mode
  repeat-last

#### Scenario: Trailing double semicolon gives round-down mode

- **WHEN** `ft;in;1|8in;;` is parsed as a query
- **THEN** the result is a unit list with members `ft`, `in`, `1|8in` and mode
  round-down

#### Scenario: A single member with a terminator is a list

- **WHEN** `in;` is parsed as a query
- **THEN** the result is a unit list with the single member `in` and mode
  repeat-last

#### Scenario: Member text keeps the user's spacing

- **WHEN** `ft; in ;1|8 in` is parsed as a query
- **THEN** the member texts are `ft`, `in`, and `1|8 in`

#### Scenario: Function call member is accepted

- **WHEN** `tempF(60);K` is parsed as a query
- **THEN** the result is a unit list whose first member is a function call

#### Scenario: Empty member is rejected

- **WHEN** `ft;;in` is parsed as a query
- **THEN** a `ParseException` is thrown

#### Scenario: Too many trailing semicolons are rejected

- **WHEN** `ft;in;;;` is parsed as a query
- **THEN** a `ParseException` is thrown

#### Scenario: Bare function name member is rejected

- **WHEN** `tempF;K` is parsed as a query
- **THEN** a `ParseException` is thrown

#### Scenario: Error position refers to the full text

- **WHEN** `ft;in;1|8 xx(` is parsed as a query
- **THEN** the `ParseException` reports a column within the third member,
  measured from the start of the full text

### Requirement: Unit lists are only valid as a conversion target

`parseExpression()` SHALL NOT accept a unit list.  A `SEMICOLON` token
encountered while parsing an expression SHALL raise a `ParseException`
stating that unit lists are only allowed as a conversion target.

#### Scenario: Semicolon in an expression is rejected

- **WHEN** `parseExpression("ft;in")` is called
- **THEN** a `ParseException` is thrown whose message says unit lists are only
  allowed as a conversion target

#### Scenario: Unit list in the Convert-from field with a target is an error

- **WHEN** `evaluate("ft;in", "m")` is called
- **THEN** the state is `EvaluationError`

#### Scenario: Unit list alone in the Convert-from field is an error

- **WHEN** `evaluate("ft;in", "")` is called
- **THEN** the state is `EvaluationError` whose message says unit lists are
  only allowed as a conversion target

### Requirement: Unit list conformability

Every member of a unit list SHALL be conformable with the first member, and
the input SHALL be conformable with the first member.  Conformability SHALL
ignore dimensionless primitive units (such as radian), as single-unit
conversion does.  The two failures SHALL produce different error messages:
one naming the member that does not match the first member, and one naming
the input and the first member.

#### Scenario: Member not conformable with the first member

- **WHEN** `evaluate("m", "ft;kg")` is called
- **THEN** the state is `EvaluationError` whose message names `kg` and `ft`

#### Scenario: Input not conformable with the list

- **WHEN** `evaluate("m", "lb;oz")` is called
- **THEN** the state is `EvaluationError` whose message reports that the input
  cannot be converted to the list's dimension

#### Scenario: Dimensionless units are ignored

- **WHEN** `evaluate("23.437754 deg", "deg;arcmin;arcsec")` is called
- **THEN** the state is `UnitListConversionResult`

### Requirement: Unit list breakdown algorithm

The core domain SHALL provide a pure Dart breakdown function, with no Flutter
dependency, that takes the input quantity, the member quantities, the mode,
the precision (in significant digits), and the set of dimensionless unit ids.
It SHALL perform the conformability checks above and return a structured
breakdown: a `negative` flag, a `rounded` flag, and a list of parts, each with
a member index, a count, and whether the count is a whole number.

The algorithm SHALL work on the absolute value of the input.  It SHALL treat
repeat-last mode as plain mode with the last member repeated once.  For each
member in order:

- Every member except the last in plain or repeat-last mode SHALL take the
  whole-number count that fits in the remaining value, rounded toward zero,
  subject to the zero tolerance below.  A member with a negative value
  therefore takes a negative count.
- The last member in plain or repeat-last mode SHALL take the whole
  remaining value as a fractional count.
- In round-down mode every member, including the last, SHALL take a
  whole-number count, and any value left over SHALL be discarded.

**Zero tolerance.**  The tolerance SHALL be `T = |input| × 10^(−precision)`,
in base units.  A whole-number count that is within `T` of a whole number,
measured in base units, SHALL snap to that whole number, in either direction.
A remaining value no larger than `T` SHALL count as zero, and the breakdown
SHALL stop.  The fractional count on the last member SHALL NOT be snapped
with `T`; it SHALL be marked as a whole number only when it is within
`|count| × 10^(−precision)` of one, so that it would display as a whole
number at the current precision.
The implementation SHALL carry a docstring explaining why the tolerance is
relative to the whole input rather than to each part's display: a per-part
rule would discard visible remainders at low precision.

Zero counts SHALL be omitted from the parts, wherever they fall.  If every
count is zero, the parts SHALL be a single whole-number part of zero on the
last member.  `rounded` SHALL be true only in round-down mode, when a
remaining value larger than `T` was discarded, and the parts are not the
single zero part.

The algorithm SHALL divide by member values with the same division-by-zero
check as `Quantity` division, so a member whose value is zero raises
`EvalException('Division by zero')` rather than an uncaught error.

#### Scenario: Plain mode puts the remainder on the last member

- **WHEN** `1 m` is broken down over `ft`, `in`, `1|8in` in plain mode at
  precision 8
- **THEN** the parts are 3 (whole) on `ft`, 3 (whole) on `in`, and about
  2.9606299 (fractional) on `1|8in`

#### Scenario: Repeat-last mode separates the last whole count

- **WHEN** `1 m` is broken down over `ft`, `in`, `1|8in` in repeat-last mode
  at precision 8
- **THEN** the parts are 3 on `ft`, 3 on `in`, 2 (whole) on `1|8in`, and about
  0.96062992 (fractional) on `1|8in`

#### Scenario: Round-down mode discards the remainder

- **WHEN** `1 m` is broken down over `ft`, `in`, `1|8in` in round-down mode
- **THEN** the parts are 3 on `ft`, 3 on `in`, and 2 on `1|8in`
- **AND** `rounded` is true

#### Scenario: Exact result stops early

- **WHEN** `1 day` is broken down over `hour`, `min`, `sec` in plain mode
- **THEN** the only part is 24 (whole) on `hour`

#### Scenario: Exact result in round-down mode is not marked rounded

- **WHEN** `1 day` is broken down over `hr`, `min`, `sec` in round-down mode
- **THEN** the only part is 24 on `hr` and `rounded` is false

#### Scenario: Zero parts in the middle are skipped

- **WHEN** `1.01 ft` is broken down over `ft`, `in`, `1|8in` in plain mode at
  precision 8
- **THEN** the parts are 1 on `ft` and about 0.96 (fractional) on `1|8in`,
  with no part on `in`

#### Scenario: Leading zero parts are skipped

- **WHEN** `1 oz` is broken down over `lb`, `oz` in plain mode
- **THEN** the only part is 1 on `oz`

#### Scenario: Floating-point dust is treated as zero

- **WHEN** `1 ft` is broken down over `in`, `1|8in` in plain mode at
  precision 8
- **THEN** the only part is 12 (whole) on `in`

#### Scenario: Counts snap upward within the tolerance

- **WHEN** `2.9999999999 ft` is broken down over `ft`, `in` in plain mode at
  precision 8
- **THEN** the only part is 3 (whole) on `ft`

#### Scenario: Low precision keeps a visible remainder

- **WHEN** `12.4 ft` is broken down over `ft`, `in` in plain mode at
  precision 2
- **THEN** the parts are 12 on `ft` and about 4.8 on `in`

#### Scenario: Low precision drops an invisible remainder

- **WHEN** `12.04 ft` is broken down over `ft`, `in` in plain mode at
  precision 2
- **THEN** the only part is 12 on `ft`

#### Scenario: Last fractional count is not rounded by the tolerance

- **WHEN** `12.4 ft` is broken down over `ft`, `in` in plain mode at
  precision 2
- **THEN** the count on `in` is about 4.8, not 5

#### Scenario: Last count that displays as whole is marked whole

- **WHEN** `0.25 in` is broken down over `in`, `1|8in` in plain mode at
  precision 8
- **THEN** the only part is 2 (whole) on `1|8in`

#### Scenario: Zero input gives zero of the last member

- **WHEN** `0 m` is broken down over `ft`, `in` in plain mode
- **THEN** the only part is 0 (whole) on `in`

#### Scenario: All-zero round-down result gives zero of the last member

- **WHEN** `1 mm` is broken down over `ft`, `in` in round-down mode
- **THEN** the only part is 0 (whole) on `in`
- **AND** `rounded` is true

#### Scenario: Zero input in round-down mode is not rounded

- **WHEN** `0 m` is broken down over `ft`, `in` in round-down mode
- **THEN** the only part is 0 (whole) on `in`
- **AND** `rounded` is false

#### Scenario: Negative input

- **WHEN** `-1 m` is broken down over `ft`, `in` in plain mode at precision 8
- **THEN** `negative` is true and the parts are 3 on `ft` and about 3.3700787
  on `in`

#### Scenario: Negative member rounds toward zero

- **WHEN** `1 m` is broken down over `-1 ft`, `in` in plain mode at
  precision 8
- **THEN** the parts are -3 (whole) on `-1 ft` and about 3.3700787
  (fractional) on `in`

#### Scenario: Negative last member in repeat-last mode

- **WHEN** `1 m` is broken down over `ft`, `-1 in` in repeat-last mode at
  precision 8
- **THEN** the parts are 3 on `ft`, -3 (whole) on `-1 in`, and about
  -0.37007874 (fractional) on `-1 in`

#### Scenario: Zero-valued member raises division by zero

- **WHEN** `1 m` is broken down over `0 ft`, `in`
- **THEN** an `EvalException` with the message `Division by zero` is thrown

### Requirement: Unit list result formatting

The presentation layer SHALL format a breakdown, with the member texts, the
user's precision, and the user's notation, into a single result string:

- A whole-number count `k` on a member whose text starts with `1|` followed
  by a number `d` (the denominator) SHALL be written as the member text with
  the leading `1` replaced by `k`, when `k` is at least 1 and less than `d`
  (e.g. `2|8in`).  The count is not folded when it is zero, when the result
  would be an improper fraction (`k` ≥ `d`), or when the member text
  contains `+`, `-`, `^`, or `**`, since the fold would then change the
  value.
- Any other whole-number count SHALL be written as the count formatted with
  `formatValue`, a space, and the member text passed through
  `formatOutputUnit` (e.g. `3 ft`, `3 × 1 ft`, `2 × 3|4 cup`,
  `3 × 1|2 cup`, `0 × 1|8 in`, `3 (1|8 in + 1 mm)`).  The space SHALL be
  left out when the member text contains no letters, digits, or whitespace
  (e.g. `45°`, `30′`, `12.5″`).
- A fractional count SHALL be written the same way (e.g. `2.9606299 × 1|8in`,
  `0.37007874 in`).
- Parts SHALL be joined with ` + `.  When the breakdown is negative, the
  first part SHALL be preceded by `-` and the parts SHALL be joined with
  ` - `.
- The string SHALL begin with `= `.

When `rounded` is true, a separate note SHALL read
`rounded down to nearest <last member text>`.

#### Scenario: Plain list result

- **WHEN** `evaluate("m", "ft;in;1|8in")` is called at precision 8
- **THEN** the formatted result is `= 3 ft + 3 in + 2.9606299 × 1|8in`

#### Scenario: Repeat-last list result

- **WHEN** `evaluate("m", "ft;in;1|8in;")` is called at precision 8
- **THEN** the formatted result is
  `= 3 ft + 3 in + 2|8in + 0.96062992 × 1|8in`

#### Scenario: Round-down list result

- **WHEN** `evaluate("m", "ft;in;1|8in;;")` is called
- **THEN** the formatted result is `= 3 ft + 3 in + 2|8in`
- **AND** the rounding note is `rounded down to nearest 1|8in`

#### Scenario: Exact result shows one part

- **WHEN** `evaluate("day", "hour;min;sec")` is called
- **THEN** the formatted result is `= 24 hour`

#### Scenario: Numerator other than 1 is not folded

- **WHEN** a whole count of 2 falls on the member `3|4 cup`
- **THEN** that part is written `2 × 3|4 cup`

#### Scenario: Count of 1 on a 1| member

- **WHEN** a whole count of 1 falls on the member `1|2 tsp`
- **THEN** that part is written `1|2 tsp`

#### Scenario: Count less than the denominator is folded

- **WHEN** a whole count of 3 falls on the member `1|8in`
- **THEN** that part is written `3|8in`

#### Scenario: Count equal to the denominator is not folded

- **WHEN** `evaluate("cup", "1|2 cup;")` is called
- **THEN** the formatted result is `= 2 × 1|2 cup`

#### Scenario: Zero count is not folded

- **WHEN** `evaluate("0 m", "ftin")` is called
- **THEN** the formatted result is `= 0 × 1|8 in`

#### Scenario: Member containing + is not folded

- **WHEN** a whole count of 3 falls on the member `1|8 in + 1 mm`
- **THEN** that part is written `3 (1|8 in + 1 mm)`

#### Scenario: Member containing an exponent is not folded

- **WHEN** a whole count of 2 falls on the member `1|8^2 in`
- **THEN** that part is written `2 × 1|8^2 in`

#### Scenario: All-zero round-down result shows the rounding note

- **WHEN** `evaluate("1 mm", "ft;in;;")` is called
- **THEN** the formatted result is `= 0 in`
- **AND** the rounding note is `rounded down to nearest in`

#### Scenario: Count greater than the denominator is not folded

- **WHEN** a whole count of 3 falls on the member `1|2 cup`
- **THEN** that part is written `3 × 1|2 cup`

#### Scenario: Negative result

- **WHEN** `evaluate("-1 m", "ft;in")` is called at precision 8
- **THEN** the formatted result is `= -3 ft - 3.3700787 in`

#### Scenario: Negative member result

- **WHEN** `evaluate("m", "-1 ft;in")` is called at precision 8
- **THEN** the formatted result is `= -3 (-1 ft) + 3.3700787 in`

#### Scenario: Zero result

- **WHEN** `evaluate("0 m", "ft;in;;")` is called
- **THEN** the formatted result is `= 0 in` and there is no rounding note

#### Scenario: Symbol units are not spaced

- **WHEN** `evaluate("45.5 degree", "°;′;″")` is called
- **THEN** the formatted result is `= 45° + 30′`

#### Scenario: Fractional count on a symbol unit

- **WHEN** `evaluate("1.5 arcsec", "′;″")` is called
- **THEN** the formatted result is `= 1.5″`

### Requirement: UnitListConversionResult is an EvaluationResult subtype

`UnitListConversionResult` SHALL be a subtype of the sealed
`EvaluationResult` class, holding the formatted result string and an optional
rounding note (null unless the breakdown is rounded).  `FreeformNotifier`
SHALL produce it when the input field holds an expression and the output
field holds a unit list.

#### Scenario: Conversion to a unit list produces the result type

- **WHEN** `evaluate("5 ft + 3 in", "ft;in")` is called
- **THEN** the state is `UnitListConversionResult` with formatted result
  `= 5 ft + 3 in`

#### Scenario: No rounding note in plain mode

- **WHEN** `evaluate("m", "ft;in")` is called
- **THEN** the state's rounding note is null

### Requirement: ResultDisplay renders UnitListConversionResult

`ResultDisplay` SHALL render `UnitListConversionResult` as a column.  When the
rounding note is present, the first line SHALL be a `ResultNotice` with the
note's text (see the `result-notice` capability), the same widget that shows
the reciprocal conversion notice.  The next line SHALL be the formatted result in
`colorScheme.primary` with `FontWeight.w500`, styled like
`ConversionSuccess`'s primary line.  There SHALL be no reciprocal line.  The
container border color SHALL be `colorScheme.primary`.

#### Scenario: Rounded result shows the note above the result

- **WHEN** `ResultDisplay` receives a `UnitListConversionResult` with a
  rounding note
- **THEN** a `ResultNotice` with the note's text appears above the result
  line

#### Scenario: Unrounded result shows only the result line

- **WHEN** `ResultDisplay` receives a `UnitListConversionResult` with no
  rounding note
- **THEN** only the formatted result line is shown

### Requirement: UnitListDefinitionResult shows a unit list alias definition

`UnitListDefinitionResult` SHALL be a subtype of the sealed
`EvaluationResult` class, distinct from `FunctionDefinitionResult`, holding a
label (`<name> =`) and the alias's definition text.  `FreeformNotifier` SHALL
produce it when the input field holds exactly a unit list alias name, with no
terminator, and the output field is empty.  `ResultDisplay` SHALL render it in
the same layout as `FunctionDefinitionResult`: the label in
`colorScheme.onSurfaceVariant` at 14 sp, then the definition in
`colorScheme.primary` at 18 sp with `FontWeight.w500`.

#### Scenario: Alias name in the Convert-from field shows its definition

- **WHEN** `evaluate("ftin", "")` is called
- **THEN** the state is `UnitListDefinitionResult` with label `ftin =` and
  definition `ft;in;1|8 in`

#### Scenario: Alias with a terminator in the Convert-from field is an error

- **WHEN** `evaluate("ftin;", "")` is called
- **THEN** the state is `EvaluationError`
