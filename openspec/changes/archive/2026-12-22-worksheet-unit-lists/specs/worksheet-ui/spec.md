## MODIFIED Requirements

### Requirement: Row widget
Each row SHALL display a numeric input field, followed on its right by a label
and an expression as two stacked, left-aligned text elements, so that each
right-aligned value sits next to the label that names it.  A screen reader
SHALL read a row's label before its input field, since a plain field has no
label of its own.  A screen reader SHALL NOT read the expression, whose
abbreviations and symbols a speech engine reads badly; the label already
names the unit in words.  A unit list row's input is the segmented
field defined in the `worksheet-unit-list-rows` capability; the rest of this
requirement describes a plain row's field.

- The label SHALL be rendered in `bodyMedium` size using `onSurfaceVariant`
  color (secondary, muted).
- The expression SHALL be rendered in `bodySmall` size using `colorScheme.primary`
  color (highlighted), matching the highlight color used for freeform conversion
  results.

The input field SHALL use a numeric keyboard type.  A numeric value SHALL be
right-aligned in the field.

When the row is displaying an error value (`isError: true`), the input field
SHALL show the error string as its text rendered in `colorScheme.error`,
left-aligned, preceded by an error icon (`Icons.error_outline` in the error
color, matching the freeform error display) as the field's prefix icon, so the
error state is signaled by more than color alone.  The icon SHALL expose the
semantic label "Error", and the erroring field's own text-field semantics node
SHALL carry `SemanticsValidationResult.invalid`, so assistive technology conveys
the error state as first-class field state alongside the message text.  An
erroring field SHALL render at the same height as a non-error field, so row
spacing is unaffected by errors appearing or disappearing.  All other field
styling (border, background, padding) SHALL remain unchanged.

#### Scenario: Row shows label and expression
- **WHEN** a length worksheet row for feet is displayed
- **THEN** the label "foot" is visible in muted color and expression "ft" is
  visible in the primary highlight color

#### Scenario: Label follows the input field
- **WHEN** a worksheet row is displayed
- **THEN** the label and expression are to the right of the row's input field,
  left-aligned with the labels of the other rows

#### Scenario: Screen reader reads the label first
- **WHEN** a screen reader moves through a worksheet's rows
- **THEN** it reaches each row's label before that row's input field

#### Scenario: Screen reader skips the expression
- **WHEN** a screen reader reads the label of the Length worksheet's foot row
- **THEN** it reads "foot", and not the expression "ft"

#### Scenario: Numeric value is right-aligned
- **WHEN** a row displays a valid numeric value
- **THEN** the value is aligned to the right edge of the input field

#### Scenario: Typed value is right-aligned
- **WHEN** the user types a value into a row
- **THEN** the typed text is aligned to the right edge of the input field

#### Scenario: Error row shows message with icon
- **WHEN** a row displays an error value (e.g., `"out of bounds"`)
- **THEN** the input field shows the error string in `colorScheme.error`,
  left-aligned, with an `error_outline` prefix icon in the error color

#### Scenario: Error state exposed to assistive technology
- **WHEN** a row displays an error value
- **THEN** the error icon exposes the semantic label "Error" in the semantics
  tree

#### Scenario: Erroring field marked invalid
- **WHEN** a row displays an error value
- **THEN** the field's text-field semantics node has
  `validationResult: invalid`, and valid rows' fields do not

#### Scenario: Error row height matches normal rows
- **WHEN** one row displays an error value and another displays a valid number
- **THEN** both input fields render at the same height

#### Scenario: Normal row shows plain value
- **WHEN** a row displays a valid numeric value
- **THEN** the input field shows the value with no prefix icon and default
  (unoverridden) text color

### Requirement: Label and input column widths

All rows in a worksheet template SHALL share the same label column width, so
that every input field ends at the same horizontal position and every label
starts at the same position.

The shared label column width SHALL be the width of the widest rendered label
in the active template, with no minimum, so that the input fields get as much
width as possible.  Different templates MAY therefore have different label
column widths.  The width SHALL be subject to a maximum: the largest width at
which the input field remains at least 12 em wide (where 1 em equals the
`bodyLarge` font size), which ensures the numeric field always has sufficient
room.

Label text that exceeds the column width SHALL be truncated with an ellipsis.

#### Scenario: All input fields are equally wide

- **WHEN** a worksheet template is displayed
- **THEN** every row's input field has the same width

#### Scenario: Short-label template uses a narrow column

- **WHEN** the widest rendered label in the active template is narrower than 130 dp
- **THEN** the label column is exactly as wide as that label, and narrower than 130 dp

#### Scenario: Long-label template expands the label column

- **WHEN** the widest rendered label in the active template is within the
  maximum allowed by the 12 em input minimum
- **THEN** the label column is wide enough to display the widest label without truncation

#### Scenario: Label truncated when template has very long labels

- **WHEN** the widest label in the active template would make the input field
  narrower than 12 em
- **THEN** the label is truncated with an ellipsis and the input field is at
  least 12 em wide

### Requirement: Copy value on long press
Long-pressing a plain row's numeric input field SHALL copy its current
displayed value to the system clipboard and show a brief confirmation
snackbar.  If the field is empty, the long press SHALL be a no-op.  For a unit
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
- **THEN** the field's current text is copied to the clipboard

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

### Requirement: Transfer active value via label long press
Long-pressing a row's label area SHALL copy the active row's current value into
the pressed row's input field and trigger recalculation as if the user had
typed that value directly.  This gesture SHALL be a no-op if there is no active
row, if the pressed row is itself the active row, or if either the active row
or the pressed row is a unit list row.

The label area SHALL be the row's whole label cell: the full width of the label
column and the full height of the row, not only the painted label text, so that
a short label is still easy to hit.  The row SHALL be at least as tall as its
label, so that a label taller than its field is never clipped.

#### Scenario: Label long press transfers active value
- **WHEN** the feet row is active with value `1` and the user long-presses the inches label
- **THEN** the inches field shows `1` and all other rows recalculate from 1 inch

#### Scenario: Label long press beside a short label
- **WHEN** the feet row is active with value `1` and the user long-presses the
  inches row's label cell beyond the end of the text "inch", level with the top
  edge of the inches field
- **THEN** the inches field shows `1`

#### Scenario: Label taller than its field
- **WHEN** the text size is large enough that a row's label and expression are
  taller than its input field
- **THEN** the row is as tall as the label, and the label is not clipped

#### Scenario: Label long press with no active row is a no-op
- **WHEN** no row is active and the user long-presses a label
- **THEN** nothing happens

#### Scenario: Label long press on a unit list row is a no-op
- **WHEN** the feet row is active with value `1` and the user long-presses the "foot-inch" label
- **THEN** nothing happens

#### Scenario: Label long press from a unit list source is a no-op
- **WHEN** the "foot-inch" row is active and the user long-presses the inches label
- **THEN** nothing happens
