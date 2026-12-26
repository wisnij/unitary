# Result Copy

## Purpose

Defines how the user copies the freeform result to the system clipboard, and
which text is copied for each kind of result.

## Requirements

### Requirement: Long press copies the primary result

Long-pressing anywhere in the freeform result box SHALL copy the primary result to the system clipboard and confirm the copy as defined in the `copy-confirmation` capability.  The primary result is the line that the box shows in its larger font.  Smaller lines, such as a reciprocal, an alias, a definition line, a label, or a notice, SHALL NOT be copied.

If the primary result starts with `= `, that prefix SHALL be left out of the copied text.  If the primary result is a function conversion, shown as a function name with a value in parentheses, only the value SHALL be copied.  Otherwise, the rest SHALL be copied exactly as shown.

The long press SHALL NOT change the result, the input fields, or the focus.

#### Scenario: Single expression

- **WHEN** the box shows `8 kg m / s^2` and the user long-presses it
- **THEN** the clipboard holds `8 kg m / s^2`

#### Scenario: Conversion

- **WHEN** the box shows `= 3.2808399 ft` above a smaller reciprocal line, and the user long-presses it
- **THEN** the clipboard holds `3.2808399 ft`

#### Scenario: Reciprocal conversion

- **WHEN** the box shows a "reciprocal conversion" notice, `1 / mph`, `= 2.2369363 s/m`, and a smaller reciprocal line, and the user long-presses it
- **THEN** the clipboard holds `2.2369363 s/m`

#### Scenario: Unit definition

- **WHEN** the box shows the smaller lines `= mile` and `= 5280 ft` above `= 1609.344 m`, and the user long-presses it
- **THEN** the clipboard holds `1609.344 m`

#### Scenario: Function conversion

- **WHEN** the user converts `tempF(68)` to `tempC`, so that the box shows `tempC(20)`, and long-presses it
- **THEN** the clipboard holds `20`

#### Scenario: Function definition

- **WHEN** the box shows the label `tempF(x) =` above the function's expression, and the user long-presses it
- **THEN** the clipboard holds the expression without the label

#### Scenario: Unit list conversion

- **WHEN** the box shows a rounding notice above `= 3 ft + 3 in + 2|8in`, and the user long-presses it
- **THEN** the clipboard holds `3 ft + 3 in + 2|8in`

#### Scenario: Unit list definition

- **WHEN** the box shows the label `hms =` above `hr;min;sec`, and the user long-presses it
- **THEN** the clipboard holds `hr;min;sec`

#### Scenario: Long press on the padding

- **WHEN** the user long-presses an empty part of the box while it shows a result
- **THEN** the primary result is copied

### Requirement: No copy without a result

When the result box shows the idle hint, an error, or the placeholder for a function with no available definition, a long press SHALL NOT copy anything and SHALL NOT show a confirmation.

#### Scenario: Idle

- **WHEN** the box shows the idle hint and the user long-presses it
- **THEN** nothing is copied and no confirmation is shown

#### Scenario: Idle example can still be tapped

- **WHEN** the box shows an idle example and the user taps it
- **THEN** the example is filled in and evaluated as before

#### Scenario: Error

- **WHEN** the box shows an error message and the user long-presses it
- **THEN** nothing is copied and no confirmation is shown

#### Scenario: Function definition not available

- **WHEN** the box shows `<not available>` for a function and the user long-presses it
- **THEN** nothing is copied and no confirmation is shown
