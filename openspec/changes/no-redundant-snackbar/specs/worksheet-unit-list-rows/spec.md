## MODIFIED Requirements

### Requirement: Copy a unit list row

Long-pressing any segment of a unit list row, or invoking its "Copy value" semantics action, SHALL copy the row's segments as they are shown, written as a sum:

- Empty segments and segments whose number is zero SHALL be left out.
- Each remaining segment SHALL be written as its text followed by its member unit, with the spacing from the segmented field.
- Parts SHALL be joined with ` + `.  A part after the first whose text starts with `-` SHALL be joined with ` - ` instead, without its sign.  The first part SHALL keep its sign.
- If every segment with text is zero, the copied text SHALL be `0` followed by the last member unit.

The copied text SHALL NOT be normalized and SHALL NOT start with `= `.  The copy SHALL be confirmed as defined in the `copy-confirmation` capability.  If every segment is empty, the long press SHALL do nothing.

#### Scenario: Copy a target row

- **WHEN** the user long-presses the `ft;in` row showing `3` and `3.3700787`
- **THEN** the clipboard holds `3 ft + 3.3700787 in`

#### Scenario: Zero segments are left out

- **WHEN** the user long-presses the `ft;in` row showing `0` and `3`
- **THEN** the clipboard holds `3 in`

#### Scenario: Unnormalized source is copied as shown

- **WHEN** the user long-presses the `ft;in` row showing an empty `ft` segment and `15`
- **THEN** the clipboard holds `15 in`

#### Scenario: Negative row

- **WHEN** the user long-presses the `ft;in` row showing `-5` and `-3`
- **THEN** the clipboard holds `-5 ft - 3 in`

#### Scenario: Symbol units

- **WHEN** the user long-presses the `°;′;″` row showing `45`, `30`, and `0`
- **THEN** the clipboard holds `45° + 30′`

#### Scenario: All zero

- **WHEN** the user long-presses the `ft;in` row showing `0` and `0`
- **THEN** the clipboard holds `0 in`

#### Scenario: All empty

- **WHEN** the user long-presses a unit list row whose segments are all empty
- **THEN** nothing is copied and no snackbar is shown
