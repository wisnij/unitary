## MODIFIED Requirements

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
