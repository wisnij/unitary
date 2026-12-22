## MODIFIED Requirements

### Requirement: Conformable-units modal displays a scrollable list

Pressing the conformable-units button SHALL open a modal bottom sheet
containing a scrollable list of `ConformableEntry` items returned by
`UnitRepository.findConformable` for the evaluated quantity's dimension.

Each list item SHALL display:

- A primary text line:
  - For alias entries (`aliasFor` is non-null): `"<name> = <aliasFor>"` (e.g.
    `"B = byte"`)
  - For all other entries: the entry's `name` alone
- A secondary text line determined as follows:
  - If `functionLabel` is non-null: the `functionLabel` string (e.g.
    `'[function]'` or `'[piecewise linear function]'`)
  - Else if `definitionExpression` is non-null: the `definitionExpression`
    string (for a unit list alias, its definition, e.g. `'ft;in;1|8 in'`)
  - Else: the string `'[primitive unit]'`

#### Scenario: Modal lists conformable entries for evaluated dimension

- **WHEN** the "Convert from" expression evaluates to a length quantity and the
  button is pressed
- **THEN** the modal contains list items for `m`, `ft`, `km`, and other
  registered length units, functions, and unit list aliases, sorted
  case-insensitively by name

#### Scenario: Derived unit item shows definition expression

- **WHEN** the modal contains an entry for `calorie_th` with
  `definitionExpression: '4.184 J'`
- **THEN** the list item's secondary text is `'4.184 J'`

#### Scenario: Primitive unit item shows bracketed label

- **WHEN** the modal contains an entry for `m` with both secondary fields null
- **THEN** the list item's secondary text is `'[primitive unit]'`

#### Scenario: Function item shows bracketed function label

- **WHEN** the modal contains an entry for `tempC` with
  `functionLabel: '[function]'`
- **THEN** the list item's secondary text is `'[function]'`

#### Scenario: Piecewise function item shows bracketed piecewise label

- **WHEN** the modal contains an entry with
  `functionLabel: '[piecewise linear function]'`
- **THEN** the list item's secondary text is `'[piecewise linear function]'`

#### Scenario: Alias item shows "name = target" as primary text

- **WHEN** the modal contains an alias entry with `name: 'B'` and
  `aliasFor: 'byte'`
- **THEN** the list item's primary text is `'B = byte'`

#### Scenario: Alias item shows the target's expression as secondary text

- **WHEN** the modal contains an alias entry with `aliasFor: 'byte'` and
  `definitionExpression: '8 bit'`
- **THEN** the list item's secondary text is `'8 bit'`

#### Scenario: Unit list aliases are listed

- **WHEN** the "Convert from" field contains `m` and the button is pressed
- **THEN** the modal contains items for `ftin`, `ftin1`, `ftin2`, `ftin4`,
  `ftin8`, `ftin16`, `ftin32`, `ftin64`, and `inchfine`

#### Scenario: Unit list alias item shows its definition

- **WHEN** the modal contains an entry for the unit list alias `ftin`
- **THEN** the list item's primary text is `'ftin'` and its secondary text is
  `'ft;in;1|8 in'`

### Requirement: Selecting a list item overwrites the Convert-to field

Tapping a list item SHALL dismiss the modal and replace the entire contents of
the "Convert to" text field with the entry's `name`.  Any existing text in the
field is discarded.

Overwriting is used (rather than appending) because the selected unit is
already known to be conformable with the input; appending any existing field
content could produce a non-conformable expression.

After the field is updated, real-time evaluation SHALL be triggered as if the
user had typed the new value.

#### Scenario: Selecting an entry fills an empty Convert-to field

- **WHEN** the "Convert to" field is empty and the user taps the entry `'ft'`
- **THEN** the "Convert to" field contains `'ft'` and the modal is dismissed

#### Scenario: Selecting an entry overwrites existing Convert-to text

- **WHEN** the "Convert to" field contains `'km'` and the user taps `'ft'`
- **THEN** the "Convert to" field contains `'ft'` (not `'km ft'`) and the modal
  is dismissed

#### Scenario: Evaluation is triggered after fill

- **WHEN** the user selects an entry from the modal and the evaluation mode is
  real-time
- **THEN** evaluation runs with the updated "Convert to" value

#### Scenario: Selecting a unit list alias converts to the unit list

- **WHEN** the "Convert from" field contains `m` and the user taps the entry
  `'ftin'`
- **THEN** the modal is dismissed, the "Convert to" field contains `'ftin'`,
  and the result is the unit list conversion of `m` to `ftin`
