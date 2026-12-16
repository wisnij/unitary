## MODIFIED Requirements

### Requirement: Every evaluation state has a spoken form

A spoken label SHALL be defined for every variant of the sealed
`EvaluationResult` type, derived from the variant's display strings via the
speech formatting function (see the `quantity-formatter` capability), with
multi-line variants joined into readable sentences.  The mapping SHALL be
implemented as an exhaustive `switch` over the sealed type, so that adding a
new variant without a spoken form is a compile-time error.

- The idle state SHALL speak the instruction line and, when present, the
  example hint.
- Every success-type state (any variant other than idle and error) SHALL begin
  with "Result: ", so the announcement is distinguishable from the screen
  reader's echo of the typed input that immediately precedes it.
- The error state's spoken form SHALL begin with "Error: " followed by the
  error message.
- Conversion variants that display a reciprocal line SHALL include it in the
  spoken form after the primary result.
- A unit list conversion that displays a rounding note SHALL include the note
  in the spoken form after the result, so the value is heard first.

#### Scenario: All variants covered

- **WHEN** each `EvaluationResult` variant is passed to the spoken-form mapping
- **THEN** every variant produces a non-empty spoken label

#### Scenario: Error state announced as an error

- **WHEN** the evaluation state is `EvaluationError` with message
  `Unknown unit: "xyzzy"`
- **THEN** the spoken label is `Error: Unknown unit: "xyzzy"`

#### Scenario: Conversion result spoken with operators worded

- **WHEN** the evaluation state is a conversion success whose display string is
  `= 8 kg m / s^2`
- **THEN** the spoken label renders the symbols in words, e.g.
  `Result: equals 8 kg m per s to the power 2`

#### Scenario: Success announcement marked as a result

- **WHEN** the user types `2*3` and the evaluation settles
- **THEN** the spoken label begins with "Result: " (e.g. `Result: 6`), so the
  announcement following the input echo is heard as output, not more input

#### Scenario: Rounded unit list result spoken with its note

- **WHEN** the evaluation state is a `UnitListConversionResult` with result
  `= 3 ft + 3 in + 2|8in` and rounding note `rounded down to nearest 1|8in`
- **THEN** the spoken label is
  `Result: equals 3 ft plus 3 in plus 2 over 8in. rounded down to nearest 1 over 8in`
