## ADDED Requirements

### Requirement: UnitRepository.findConformable returns conformable unit list aliases

`findConformable` SHALL also include one entry for every registered unit list
alias whose first member evaluates to a quantity with a dimension equal to
`target`.  Each entry SHALL have:

- `name` set to the alias name
- `definitionExpression` set to the alias's `definition` text
- `functionLabel` and `aliasFor` set to `null`

An alias whose first member cannot be evaluated SHALL be silently excluded.

Unit list alias entries SHALL be sorted by `name` among the other entries.

#### Scenario: Length aliases are returned for the length dimension

- **WHEN** `findConformable` is called on the predefined repository with the
  length dimension
- **THEN** the unit list aliases in the result are exactly `ftin`, `ftin1`,
  `ftin2`, `ftin4`, `ftin8`, `ftin16`, `ftin32`, `ftin64`, and `inchfine`

#### Scenario: Unit list alias entry carries its definition

- **WHEN** `findConformable` returns an entry for the unit list alias `ftin`
- **THEN** the entry has `definitionExpression: 'ft;in;1|8 in'`,
  `functionLabel: null`, and `aliasFor: null`

#### Scenario: Aliases with a different dimension are excluded

- **WHEN** `findConformable` is called with the length dimension
- **THEN** the result contains no entry for `hms`, `uswt`, or `usvol`

#### Scenario: Alias that cannot be evaluated is excluded

- **WHEN** `findConformable` is called and the first member of a registered
  unit list alias names an unknown unit
- **THEN** that alias is absent from the result and no exception is propagated

#### Scenario: Aliases are sorted among other entries

- **WHEN** `findConformable` returns entries for the units `ft` and `m` and the
  unit list alias `ftin`
- **THEN** `ftin` comes after `ft` and before `m`

## MODIFIED Requirements

### Requirement: ConformableEntry data class

A `ConformableEntry` class SHALL be defined with the following fields:

- `name` (`String`): the primary registration name (unit/function ID or
  alias, or unit list alias name)
- `definitionExpression` (`String?`): the definition expression of the
  underlying `DerivedUnit`, the definition text of a unit list alias, or `null`
  for all other entries
- `functionLabel` (`String?`): a bracketed type label for function entries, or
  `null` for unit and unit list alias entries
- `aliasFor` (`String?`): the primary ID of the unit or function this name is
  an alias for, or `null` if this entry is not an alias.  It is `null` for unit
  list aliases, which have no underlying unit

`definitionExpression` and `functionLabel` SHALL be mutually exclusive: at
most one is non-null for any given entry.  `aliasFor` is independent and MAY
be non-null alongside either `definitionExpression` or `functionLabel`.

#### Scenario: ConformableEntry constructed for a derived unit

- **WHEN** `ConformableEntry(name: 'cal', definitionExpression: '4.184 J', functionLabel: null)` is constructed
- **THEN** `name` is `'cal'`, `definitionExpression` is `'4.184 J'`, `functionLabel` is `null`, and `aliasFor` is `null`

#### Scenario: ConformableEntry constructed for a function

- **WHEN** `ConformableEntry(name: 'tempC', definitionExpression: null, functionLabel: '[function]')` is constructed
- **THEN** `name` is `'tempC'`, `definitionExpression` is `null`, `functionLabel` is `'[function]'`, and `aliasFor` is `null`

#### Scenario: ConformableEntry constructed for a primitive unit

- **WHEN** `ConformableEntry(name: 'm', definitionExpression: null, functionLabel: null)` is constructed
- **THEN** `name` is `'m'`, `definitionExpression` is `null`, `functionLabel` is `null`, and `aliasFor` is `null`

#### Scenario: ConformableEntry constructed for an alias

- **WHEN** `ConformableEntry(name: 'metre', aliasFor: 'm')` is constructed
- **THEN** `name` is `'metre'`, `aliasFor` is `'m'`, and `definitionExpression` and `functionLabel` are `null`

#### Scenario: ConformableEntry constructed for a unit list alias

- **WHEN** `ConformableEntry(name: 'ftin', definitionExpression: 'ft;in;1|8 in')` is constructed
- **THEN** `name` is `'ftin'`, `definitionExpression` is `'ft;in;1|8 in'`, `functionLabel` is `null`, and `aliasFor` is `null`
