## MODIFIED Requirements

### Requirement: Conformable-units button enabled state

The conformable-units button enabled state SHALL be determined by an exhaustive
`switch` over all subtypes of the sealed `EvaluationResult` class.  The button
SHALL be enabled for result types that carry a well-defined evaluated quantity,
and disabled for all others.

A top-level helper `conformableBrowseEnabled(EvaluationResult result) → bool`
SHALL be defined in `freeform_state.dart` and used in both `home_screen.dart`
(for the `browseEnabled` flag) and `freeform_screen.dart` (for the
post-force-evaluate modal-open guard), so the logic is defined in exactly one
place co-located with the `EvaluationResult` sealed class.

The button SHALL be **enabled** for:

- `EvaluationSuccess` — a numeric expression result
- `ConversionSuccess` — a two-field conversion result
- `UnitDefinitionResult` — the user typed a bare unit name (e.g. `byte`)
- `FunctionConversionResult` — a function was applied to a value
- `ReciprocalConversionSuccess` — a reciprocal conversion was performed
- `UnitListConversionResult` — a conversion to a unit list (the input is an
  ordinary quantity)

The button SHALL be **disabled** for:

- `EvaluationIdle` — no input yet
- `EvaluationError` — the expression failed to evaluate
- `FunctionDefinitionResult` — a bare function name (no fixed-dimension
  quantity)
- `UnitListDefinitionResult` — a bare unit list alias name (it does not
  evaluate as an expression)

Because `EvaluationResult` is `sealed`, the Dart compiler enforces exhaustive
coverage of the `switch`; any future subtype that is not explicitly handled will
produce a compile error.

#### Scenario: Button is enabled after successful evaluation

- **WHEN** `freeformProvider` holds `EvaluationSuccess`
- **THEN** the conformable-units button is enabled

#### Scenario: Button is enabled after successful conversion

- **WHEN** `freeformProvider` holds `ConversionSuccess`
- **THEN** the conformable-units button is enabled

#### Scenario: Button is enabled for a unit definition result

- **WHEN** `freeformProvider` holds `UnitDefinitionResult` (e.g. the user typed `byte`)
- **THEN** the conformable-units button is enabled

#### Scenario: Button is enabled after a function conversion result

- **WHEN** `freeformProvider` holds `FunctionConversionResult` (e.g. `tempC(100)`)
- **THEN** the conformable-units button is enabled

#### Scenario: Button is enabled after a reciprocal conversion

- **WHEN** `freeformProvider` holds `ReciprocalConversionSuccess`
- **THEN** the conformable-units button is enabled

#### Scenario: Button is enabled after a unit list conversion

- **WHEN** `freeformProvider` holds `UnitListConversionResult`
- **THEN** the conformable-units button is enabled

#### Scenario: Button is disabled when input is idle

- **WHEN** `freeformProvider` holds `EvaluationIdle`
- **THEN** the conformable-units button is disabled

#### Scenario: Button is disabled when evaluation errored

- **WHEN** `freeformProvider` holds `EvaluationError`
- **THEN** the conformable-units button is disabled

#### Scenario: Button is disabled for a bare function definition result

- **WHEN** `freeformProvider` holds `FunctionDefinitionResult` (e.g. the user typed `tempC`)
- **THEN** the conformable-units button is disabled

#### Scenario: Button is disabled for a unit list definition result

- **WHEN** `freeformProvider` holds `UnitListDefinitionResult` (e.g. the user typed `ftin`)
- **THEN** the conformable-units button is disabled
