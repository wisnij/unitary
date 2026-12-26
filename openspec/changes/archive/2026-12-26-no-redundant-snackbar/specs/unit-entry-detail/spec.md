## MODIFIED Requirements

### Requirement: Long-press copy
The Name, Definition, and Value fields SHALL support long-press to copy their
text content to the system clipboard.  The copy SHALL be confirmed
as defined in the `copy-confirmation` capability.

#### Scenario: Long-pressing Name copies the primary ID
- **WHEN** the user long-presses the Name field
- **THEN** the primary ID is written to the clipboard, and the copy is
  confirmed as defined in `copy-confirmation`

#### Scenario: Long-pressing Definition copies the definition text
- **WHEN** the user long-presses the Definition field
- **THEN** the definition string is written to the clipboard, and the copy
  is confirmed as defined in `copy-confirmation`

#### Scenario: Long-pressing Value copies the formatted quantity
- **WHEN** the detail page is open for a unit or prefix that has a value
  and the user long-presses the Value field
- **THEN** the formatted quantity string is written to the clipboard, and
  the copy is confirmed as defined in `copy-confirmation`
