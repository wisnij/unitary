# Worksheet UI

## Purpose

Defines the user interface requirements for worksheet mode: the screen layout,
row widget appearance, real-time update behavior, template selection, clipboard
interactions, and in-session state retention.

## Requirements

### Requirement: No worksheet selected state

When no worksheet template is active (for example on first launch before the user has ever selected one), the worksheet screen SHALL NOT display any worksheet rows.  Instead it SHALL present an affordance for choosing a worksheet, whose form depends on the window size class:

- At `compact` width: the screen body SHALL show the worksheet template list
  (the same list of templates, in the same case-insensitive alphabetical order,
  used in the left pane at wider widths).  Selecting a template SHALL make it
  the active worksheet and replace the list with that worksheet's rows.
- At `medium` and `expanded` width: the left pane SHALL show the template list
  as usual and the right pane SHALL show a centered "Select a worksheet"
  placeholder, mirroring Browse mode's empty detail pane.  Selecting a template
  in the left pane SHALL make it the active worksheet and replace the
  placeholder with that worksheet's rows.

When no worksheet is selected, the AppBar SHALL show the static title text
"Worksheet" rather than a template dropdown or an active template name.

#### Scenario: First launch shows no worksheet rows
- **WHEN** the app is launched for the first time with no persisted selection
- **THEN** the worksheet screen shows no worksheet rows and no template is active

#### Scenario: Compact no-selection shows the template list
- **WHEN** the window size class is `compact` and no worksheet is selected
- **THEN** the screen body shows the worksheet template list in case-insensitive
  alphabetical order

#### Scenario: Compact selection replaces the list with the worksheet
- **WHEN** the window size class is `compact`, no worksheet is selected, and the
  user taps "Speed" in the template list
- **THEN** the speed worksheet rows are displayed and the AppBar shows the speed
  template selector

#### Scenario: Wide no-selection shows a placeholder in the right pane
- **WHEN** the window size class is `medium` or `expanded` and no worksheet is
  selected
- **THEN** the left pane shows the template list and the right pane shows a
  centered "Select a worksheet" placeholder

#### Scenario: Wide selection replaces the placeholder with the worksheet
- **WHEN** the window size class is `medium` or `expanded`, no worksheet is
  selected, and the user taps "Speed" in the left-pane list
- **THEN** the right pane shows the speed worksheet rows and "Speed" becomes the
  highlighted template

#### Scenario: AppBar title when nothing is selected
- **WHEN** no worksheet is selected, at any window size class
- **THEN** the AppBar shows the static title text "Worksheet"

### Requirement: Worksheet screen
The application SHALL provide a worksheet screen accessible as a top-level
destination from the app's top-level navigation.  When a worksheet template is
active, the screen SHALL display that worksheet's rows as a scrollable vertical
list of labeled numeric input fields.  When no template is active, the screen
SHALL instead present a worksheet-selection affordance as defined by the "No
worksheet selected state" requirement.

The worksheet screen SHALL be a top-level destination equivalent to the freeform
screen.  Its AppBar leading affordance is governed by the adaptive-navigation
capability (a hamburger drawer toggle at compact/medium widths; no leading icon
at expanded width, where the navigation rail is used).  No back-arrow SHALL
appear in the worksheet AppBar.

#### Scenario: Worksheet screen accessible from navigation
- **WHEN** the user selects "Worksheet" from the drawer or the navigation rail
- **THEN** the worksheet screen is displayed

#### Scenario: Rows displayed for active worksheet
- **WHEN** the worksheet screen is open with the `length` template active
- **THEN** 9 labeled numeric input fields are displayed, one per row

#### Scenario: No back-arrow in worksheet AppBar
- **WHEN** the worksheet screen is displayed
- **THEN** the AppBar does not show a back-arrow

#### Scenario: Active destination indicated
- **WHEN** the worksheet screen is active
- **THEN** the active navigation surface (drawer or rail) highlights the
  "Worksheet" entry and does not highlight the "Freeform" entry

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

### Requirement: Real-time cross-row update
The worksheet engine SHALL be invoked synchronously on every keystroke in any
row.  When the engine completes, all non-active rows SHALL update their
displayed values immediately.

The active row (the one being edited) SHALL NOT be overwritten by the engine.

#### Scenario: Active row preserved during update
- **WHEN** the user is typing in the `m` row
- **THEN** the `m` row continues to show exactly what the user typed, not a recomputed value

#### Scenario: Other rows update immediately on keystroke
- **WHEN** the user types `1` in the `m` row
- **THEN** all other rows display their computed equivalents without delay

### Requirement: Source transfer on keystroke only
Typing in a row makes it the active (source) row.  Merely focusing a row (tapping without typing) SHALL NOT transfer source ownership and SHALL NOT trigger recalculation.

#### Scenario: Focus without typing does not recalculate
- **WHEN** the user taps a non-active row without typing
- **THEN** no recalculation occurs and other rows retain their current values

#### Scenario: Keystroke transfers source
- **WHEN** the user begins typing in a previously non-active row
- **THEN** that row becomes the active row and other rows recalculate from it

### Requirement: Source row visual indicator
The active (source) row — the row whose value drives the conversion — SHALL be
visually identifiable by an indicator that meets a WCAG 2.x contrast ratio of
at least 3:1 against adjacent colors in both light and dark themes, and that
does not rely on color alone.

- The source row's value field SHALL render its enabled border in
  `colorScheme.primary` at 2 dp width; non-source rows keep the default
  `outline` border at default width.  The width difference is the non-color
  cue.
- The source row's field MAY additionally carry a supplementary background
  tint; the tint is not required to meet any contrast threshold on its own.
- The border treatment SHALL NOT change the field's overall height or the
  row's layout relative to non-source rows.

#### Scenario: Source row border visible in light mode
- **WHEN** the user types into a worksheet row in the light theme
- **THEN** that row's field shows a `primary`-colored 2 dp border whose
  contrast against the surface is at least 3:1, and other rows show the
  default border

#### Scenario: Indicator does not rely on color alone
- **WHEN** the source row's border is compared to a non-source row's border
- **THEN** they differ in width (2 dp vs default), not only in color

#### Scenario: Row heights unchanged
- **WHEN** a row becomes the source row
- **THEN** its field height and the vertical spacing of the worksheet rows are
  unchanged

#### Scenario: Focus without keystroke does not move the indicator
- **WHEN** the user taps a different row without typing
- **THEN** the source-row indicator remains on the previous source row

### Requirement: Worksheet selector
The worksheet template selector SHALL list all predefined worksheet templates by
name, sorted in case-insensitive alphabetical order, and selecting a template
SHALL make it the active worksheet.  Its presentation SHALL depend on the
window size class and on whether a worksheet is currently active:

- At `compact` width with a worksheet active: the selector SHALL be a dropdown
  in the AppBar.  The selected item displayed in the AppBar when the dropdown is
  closed SHALL use `titleLarge` font size; the items in the open dropdown menu
  SHALL use `bodyLarge` font size.
- At `compact` width with no worksheet active: the selector SHALL be the
  full-screen template list defined by the "No worksheet selected state"
  requirement (there is no dropdown, since there is no selected item to show).
- At `medium` and `expanded` width: the selector SHALL be a left-pane list of
  templates shown beside the active worksheet (or the placeholder), with the
  active template highlighted when one is active; the AppBar SHALL show the
  active template's name as static title text when a worksheet is active, and
  the static text "Worksheet" when none is active.

#### Scenario: Compact width uses an AppBar dropdown
- **WHEN** the window size class is `compact`, a worksheet is active, and the
  user opens the worksheet selector
- **THEN** a dropdown lists all 12 predefined template names in case-insensitive
  alphabetical order (Angle, Area, Currency, Digital Storage, Energy, Length,
  Mass, Pressure, Speed, Temperature, Time, Volume)

#### Scenario: Compact selection switches the worksheet
- **WHEN** the window size class is `compact`, a worksheet is active, and the
  user selects "Speed" from the dropdown
- **THEN** the speed worksheet rows are displayed

#### Scenario: Wide width uses a left-pane list
- **WHEN** the window size class is `medium` or `expanded` and a worksheet is
  active
- **THEN** the templates are listed in a left pane in case-insensitive
  alphabetical order with the active template highlighted, and the AppBar shows
  the active template's name as static text

#### Scenario: Wide selection switches the worksheet in the right pane
- **WHEN** the window size class is `medium` or `expanded` and the user taps
  "Speed" in the left-pane list
- **THEN** the right pane shows the speed worksheet rows and "Speed" becomes the
  highlighted template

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

### Requirement: In-session value retention
Worksheet display values SHALL be retained when the user navigates away from
the worksheet screen (e.g., to freeform or settings) and then returns within
the same app session.

#### Scenario: Values retained after navigation away and back
- **WHEN** the user enters values in a worksheet, navigates to freeform, then returns to the worksheet
- **THEN** the previously entered values are still displayed

### Requirement: Values reset between sessions
Worksheet display values SHALL be cleared when the app is restarted.  There is
no persistent storage in Phase 6.

#### Scenario: Values cleared on app restart
- **WHEN** the app is restarted after entering worksheet values
- **THEN** all worksheet fields are empty

### Requirement: Per-worksheet value isolation
Each worksheet template SHALL maintain its own independent set of display
values.  Switching to a different worksheet and back SHALL preserve the
original worksheet's values for the duration of the session.

#### Scenario: Switching worksheets preserves each worksheet's values
- **WHEN** the user enters values in the length worksheet, switches to mass, enters values there, then switches back to length
- **THEN** the length worksheet still shows the values entered before switching
