## MODIFIED Requirements

### Requirement: Copy value on long press
Long-pressing a plain row's numeric input field SHALL copy its current
displayed value to the system clipboard and confirm the copy as defined in the
`copy-confirmation` capability.  If the field is empty, the long press SHALL be a no-op.  For a unit
list row, the copied text is defined in the `worksheet-unit-list-rows`
capability.  The long press SHALL copy instead of focusing the field or
selecting its text, except on the field that has focus: there the long press
SHALL keep the text field's own behavior, selecting text and showing the text
menu, and SHALL NOT copy.

The same copy action SHALL also be exposed to assistive technology as a
labeled custom semantics action (label "Copy value"), so screen-reader users
can discover and trigger it without knowing the long-press gesture.

#### Scenario: Long press copies value
- **WHEN** the user long-presses a non-empty numeric input field of a plain row
- **THEN** the field's current text is copied to the clipboard, and the copy is
  confirmed as defined in `copy-confirmation`

#### Scenario: Long press does not select text
- **WHEN** the user long-presses a numeric input field that does not have focus
- **THEN** the field does not gain focus and none of its text is selected

#### Scenario: Long press on the focused field shows the text menu
- **WHEN** the user long-presses the numeric input field that has focus
- **THEN** nothing is copied, and the field selects text and shows its text menu

#### Scenario: Long press on empty field is a no-op
- **WHEN** the user long-presses an empty numeric input field
- **THEN** nothing is copied and no snackbar is shown

#### Scenario: Copy action discoverable via semantics
- **WHEN** assistive technology inspects a row's numeric input field
- **THEN** a custom semantics action labeled "Copy value" is exposed, and
  invoking it copies the field's value to the clipboard
