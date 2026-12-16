## MODIFIED Requirements

### Requirement: History entry captures the formatted result
Each history entry SHALL additionally store the formatted output of the
evaluation at the moment it was recorded (the `result` field).  This value is
derived from the `EvaluationResult` state using an exhaustive switch:

- `EvaluationSuccess` → `formattedResult` as-is (e.g. `"1.524 m"`)
- `ConversionSuccess` → `formattedResult` with leading `"= "` stripped (e.g. `"8.04672 km"`)
- `UnitDefinitionResult` → `formattedResult` with leading `"= "` stripped (e.g. `"1 m"`)
- `ReciprocalConversionSuccess` → `formattedResult` with leading `"= "` stripped
- `FunctionConversionResult` → `"functionName(formattedValue)"` (e.g. `"tempC(20)"`)
- `FunctionDefinitionResult` → `""` (no numeric result)
- `UnitListConversionResult` → `formattedResult` with leading `"= "` stripped
  (e.g. `"3 ft + 3 in + 2|8in"`); the rounding note is not stored
- `UnitListDefinitionResult` → `""` (no numeric result)

When `result` is non-empty, the history modal SHALL display the entry as
`"from = result"`.  When `result` is empty, only `from` SHALL be shown.
Deduplication equality is based solely on the `(from, to)` pair; `result` is
not considered, so a re-evaluated entry always refreshes the stored result.
Entries stored before this field was introduced SHALL deserialize with
`result = ""`.

#### Scenario: Entry with result shows "from = result" label
- **WHEN** a history entry has a non-empty result field
- **THEN** the modal displays it as "from = result" (e.g. "5 miles = 8.04672 km")

#### Scenario: Entry without result shows only from
- **WHEN** a history entry has an empty result field (e.g. a function definition lookup)
- **THEN** the modal displays only the from value

#### Scenario: Unit list conversion is recorded with its result
- **WHEN** the user converts `m` to `ft;in`
- **THEN** the history entry's result is the formatted sum without the
  leading `"= "` (e.g. `"3 ft + 3.3700787 in"`)

#### Scenario: Re-evaluating an existing pair updates the result
- **WHEN** the user evaluates a (from, to) pair already in history
- **THEN** the entry is moved to the top and its result reflects the new evaluation
