# Worksheet Unit List Rows

## Purpose

Let a worksheet row be a unit list, written out (`ft;in`) or given as an
alias (`hms`), shown as one outlined field divided into a segment per member,
any of which the user can type into.

## Requirements

### Requirement: Unit list row text

A unit list row's cell text SHALL be its segment texts, one per member in member order, joined with `;` (for example `"3;3.3700787"` for `ft;in`).  This text is what the engine reads for a unit list source row, what it returns for a unit list target row, and what the worksheet state holds.

A text whose number of `;`-separated parts differs from the row's member count SHALL be treated as invalid input.  For display, such a text SHALL be padded with empty segments or truncated to the member count.

#### Scenario: Target row text joins the segments

- **WHEN** the `ft;in` row is a target and the base value is 1 m, at precision 8
- **THEN** its cell text is `"3;3.3700787"`

#### Scenario: Wrong segment count is invalid

- **WHEN** the `ft;in` row is the source with text `"5"`
- **THEN** every other row is cleared, and the row shows `5` in its first segment and an empty second segment

### Requirement: Unit list row expression

A `UnitListRow`'s expression SHALL be a unit list written out (such as `ft;in`) or a unit list alias name (such as `hms`), which `ExpressionParser.parseQuery` turns into a `UnitListNode` in plain mode.  If the expression parses to anything else, or to a `UnitListNode` in repeat-last or round-down mode, every cell result for that row SHALL be the error label `"error"`.

#### Scenario: Written-out list

- **WHEN** a `UnitListRow` has the expression `lb;oz`
- **THEN** the row has two members, `lb` and `oz`

#### Scenario: Alias

- **WHEN** a `UnitListRow` has the expression `hms`
- **THEN** the row has three members, `hr`, `min`, and `sec`

#### Scenario: Trailing semicolon is an error

- **WHEN** a `UnitListRow` has the expression `ft;in;` and another row is the source
- **THEN** the row's cell result is the error `"error"`

### Requirement: Unit list row as source

When a unit list row is the source, the engine SHALL compute the base quantity as the sum, over all members, of the segment's number times the member's value.  An empty segment SHALL count as 0.  When every segment is empty, or any non-empty segment is not a valid number, every other row SHALL be cleared, as for an empty or invalid plain source.  When a member is not conformable with the first member, every other row SHALL be cleared.

#### Scenario: Sum of segments

- **WHEN** the `ft;in` row is the source with text `"5;3"`
- **THEN** the `in` row shows `63`

#### Scenario: Empty segment counts as zero

- **WHEN** the `ft;in` row is the source with text `";6"`
- **THEN** the `ft` row shows `0.5`

#### Scenario: All segments empty clears the other rows

- **WHEN** the `ft;in` row is the source with text `";"`
- **THEN** every other row is empty

#### Scenario: Incomplete number clears the other rows

- **WHEN** the `ft;in` row is the source with text `"5;-"`
- **THEN** every other row is empty

#### Scenario: Negative segments

- **WHEN** the `ft;in` row is the source with text `"-5;-3"`
- **THEN** the `in` row shows `-63`

### Requirement: Unit list row as target

When a unit list row is a target, the engine SHALL break the base quantity down over the row's members with the plain-mode unit list breakdown at the user's precision.  Every member SHALL get a segment: a member with no part in the breakdown SHALL show `0`.  Counts SHALL be formatted with `formatValue` at the user's precision and notation.  When the breakdown is negative, every non-zero count SHALL be prefixed with `-`.  When the base quantity is not conformable with the members, the row SHALL show the error `"wrong unit type"`.

#### Scenario: Breakdown into segments

- **WHEN** the `m` row is the source with `1` at precision 8
- **THEN** the `ft;in` row shows `3` and `3.3700787`

#### Scenario: Zero member shows zero

- **WHEN** the `in` row is the source with `3`
- **THEN** the `ft;in` row shows `0` and `3`

#### Scenario: Zero in the middle

- **WHEN** the `s` row is the source with `3605`
- **THEN** the `hr;min;sec` row shows `1`, `0`, and `5`

#### Scenario: Negative value puts the sign on every non-zero segment

- **WHEN** the `in` row is the source with `-63`
- **THEN** the `ft;in` row shows `-5` and `-3`

#### Scenario: Negative value with a zero segment

- **WHEN** the `in` row is the source with `-60`
- **THEN** the `ft;in` row shows `-5` and `0`

#### Scenario: Target result reads back to the same value

- **WHEN** a unit list target row's segments are entered unchanged as a source
- **THEN** the other rows show the same values as before, to within the display precision

### Requirement: Source row keeps its segments until another row receives input

A keystroke in any segment of a unit list row SHALL make that row the source, with a text made of the edited segment and the row's other segments as they stand.  While the row is the source, the engine SHALL NOT change any of its segments.  The row SHALL be recomputed as a target only when a different row receives input.

#### Scenario: Editing one segment keeps the others

- **WHEN** the `ft;in` row shows `3` and `3.3700787` as a target, and the user changes the `ft` segment to `4`
- **THEN** the `in` segment still shows `3.3700787`, and the other rows show the conversion of 4 ft 3.3700787 in

#### Scenario: Unnormalized source is kept

- **WHEN** the user types `15` into the `in` segment of the `ft;in` row, whose `ft` segment is empty
- **THEN** the row still shows an empty `ft` segment and `15` in the `in` segment, and the `ft` row shows `1.25`

#### Scenario: Normalized when another row receives input

- **WHEN** the `ft;in` row is the source showing an empty `ft` segment and `15`, and the user then types `15` into the `in` row
- **THEN** the `ft;in` row shows `1` and `3`

### Requirement: Segmented field

A unit list row's input SHALL be a single outlined box with the same border, height, and padding as a plain row's field, divided by thin vertical dividers into one segment per member, in member order.

Each segment SHALL be an editable numeric text field with right-aligned text, using the same numeric keyboard and input filter as a plain row, and followed by its member unit.  The unit SHALL be shown whether or not the segment has text or focus.  The unit SHALL be the member text passed through `formatOutputUnit`.  A space SHALL separate the number from the unit, except when the member text contains no letters, digits, or whitespace (such as `°`, `′`, and `″`).

The source-row indicator SHALL apply to the outer box.

#### Scenario: One segment per member

- **WHEN** the Mass worksheet is displayed
- **THEN** the "pound-ounce" row shows one box with two segments, followed by the units `lb` and `oz`

#### Scenario: Units show in empty segments

- **WHEN** the `ft;in` row is empty and has no focus
- **THEN** both segments still show their units, `ft` and `in`

#### Scenario: Word units are spaced

- **WHEN** the `ft;in` row shows `3` and `3.3700787`
- **THEN** the segments read `3 ft` and `3.3700787 in`

#### Scenario: Symbol units are not spaced

- **WHEN** the `°;′;″` row shows `45`, `30`, and `0`
- **THEN** the segments read `45°`, `30′`, and `0″`

#### Scenario: Fraction members are marked as multipliers

- **WHEN** a unit list row has the member `1|8 in`
- **THEN** that segment's unit reads `× 1|8 in`

#### Scenario: Same height as a plain row

- **WHEN** a worksheet shows a unit list row and a plain row
- **THEN** both rows' boxes have the same height

#### Scenario: Source indicator on the whole box

- **WHEN** the user types into a segment of a unit list row
- **THEN** the row's outer box shows the 2 dp `primary` source border

### Requirement: Segment widths

Every segment except the first SHALL be as wide as its current text, its unit, and its padding, and at least 48 dp.  When the segments fit in the row, the first segment SHALL take the remaining width, so that the right-aligned numbers sit together at the right of the box.  When they don't fit, the first segment SHALL also be sized to its contents, and the row SHALL scroll horizontally.

#### Scenario: First segment takes the remainder

- **WHEN** the `lb;oz` row shows `2` and `3.2739619` on a 411 dp wide screen
- **THEN** the `oz` segment is as wide as `3.2739619 oz` plus padding, and the `lb` segment fills the rest of the box

#### Scenario: Short segment keeps a touch target

- **WHEN** a segment other than the first is empty
- **THEN** it is at least 48 dp wide

#### Scenario: Leading segment widens as the user types

- **WHEN** the user types `1234` into the `ft` segment
- **THEN** the `ft` segment widens to fit the text, and the `in` segment narrows

### Requirement: Horizontal scrolling

When a unit list row's segments are wider than the box, the row SHALL scroll horizontally inside the box.  The row SHALL start scrolled to its left edge.  Each edge where content is clipped SHALL show a fade.  When a segment gains focus, the row SHALL scroll so that the segment is visible.

#### Scenario: Overflowing row starts at the left

- **WHEN** a unit list row with five members is displayed in a box too narrow for all its segments
- **THEN** the first segment is fully visible and the right edge shows a fade

#### Scenario: Both edges faded in the middle

- **WHEN** an overflowing row is scrolled partway
- **THEN** both edges show a fade

#### Scenario: Focused segment scrolled into view

- **WHEN** focus moves to a segment that is clipped
- **THEN** the row scrolls so that segment is fully visible

#### Scenario: Fitting row has no fade

- **WHEN** a unit list row's segments fit in the box
- **THEN** the row does not scroll and shows no fade

### Requirement: Segment focus order

Every segment except the last SHALL use the "next" input action, and submitting it SHALL move focus to the following segment of the same row.  The last segment SHALL keep the input action of a plain row's field.

#### Scenario: Next moves to the following segment

- **WHEN** the user submits the `hr` segment of the `hr;min;sec` row with the "next" key
- **THEN** focus moves to the `min` segment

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

### Requirement: Unit list row errors

When a unit list row displays an error value, its segments SHALL be empty, its dividers SHALL be hidden, and the error icon and message SHALL be drawn over the box, left-aligned, in `colorScheme.error`.  The icon SHALL expose the semantic label "Error", and every segment's text-field semantics node SHALL carry `SemanticsValidationResult.invalid`.  The box SHALL keep its normal height.  When any segment gains focus, the error SHALL no longer be drawn and the segments SHALL be shown, ready for input.

#### Scenario: Error drawn over the segments

- **WHEN** a unit list row displays the error `"wrong unit type"`
- **THEN** the box shows the `error_outline` icon and `wrong unit type`, left-aligned, and no segment text or dividers

#### Scenario: Focus reveals the segments

- **WHEN** the user taps a unit list row that displays an error
- **THEN** the error is no longer drawn and the row's empty segments are shown

#### Scenario: Error height

- **WHEN** a unit list row displays an error
- **THEN** its box has the same height as a plain row's box

#### Scenario: Error exposed to assistive technology

- **WHEN** a unit list row displays an error
- **THEN** the semantics tree contains the "Error" label and the message, and every segment's text field is marked invalid

### Requirement: Segment semantics

Each segment's semantics label SHALL be the row label and a name for the member, separated by a comma (for example "foot-inch, inch").  A member that is a single unit, with or without a prefix, SHALL be named by the unit's main name in the unit database (with the prefix's name in front); any other member SHALL be named by its text.  Each segment SHALL expose the "Copy value" custom semantics action, which copies the whole row.  The unit text drawn after each segment SHALL NOT be a separate item for assistive technology, since the segment's label already names the unit.

#### Scenario: Segment label

- **WHEN** assistive technology inspects the `in` segment of the "foot-inch" row
- **THEN** its label is "foot-inch, inch"

#### Scenario: Symbol unit segment label

- **WHEN** assistive technology inspects the `′` segment of the "degree-min-sec" row
- **THEN** its label is "degree-min-sec, arcmin"

#### Scenario: Member that is not a single unit

- **WHEN** assistive technology inspects the `1|8 in` segment of a `ft;1|8 in` row
- **THEN** its label ends with "1|8 in"

#### Scenario: Unit text is not a separate item

- **WHEN** a screen reader moves through the "foot-inch" row
- **THEN** it stops on each segment, and not on the `ft` or `in` text drawn after them

#### Scenario: Copy action on every segment

- **WHEN** assistive technology inspects any segment of a unit list row
- **THEN** it exposes a "Copy value" action that copies the whole row
