## Context

Worksheets show one numeric `TextField` per row, laid out in a three-column `Table`: an intrinsic-width label column (130 dp minimum, a maximum that keeps the input at least 12 em wide), an 8 dp spacer, and a flexible input column.  Each row has a `WorksheetRowKind` (`UnitRow` or `FunctionRow`).  The engine (`computeWorksheet`) takes the source row's index and text and returns one `WorksheetCellResult` (text plus error flag) per row.  The provider keeps the source row's raw text and stores the source as `(rowIndex, text)` in SharedPreferences.

Unit lists already exist in freeform mode: `ExpressionParser.parseQuery` returns a `UnitListNode` (members, mode, optional alias name) for `ft;in` or an alias such as `hms`, `breakDownUnitList` does the breakdown in pure core Dart, and `formatUnitListResult` writes it as `= 3 ft + 3 in`.  The breakdown was built to be reused here.

All worksheets are still predefined; user-defined rows arrive in Phase 12.  So in this change the only unit list rows are the four added to the built-in templates, and some states (row errors, very long lists) are reachable only in tests until then.

On a 360 dp phone the input column is about 190 dp wide; on a 411 dp phone about 240 dp; at tablet width (content capped at 600 dp) about 360 dp.

## Goals / Non-Goals

**Goals:**

- Unit list rows, written out or as an alias, work as both source and target, with one segment per member.
- A unit list row looks like one field, like every other row.
- Segments stay usable on a phone, and long lists degrade to sideways scrolling rather than unreadable segments.
- The engine, state, and persistence keep their string-based shape, so plain rows are unaffected.

**Non-Goals:**

- Repeat-last (`;`) or round-down (`;;`) modes in worksheets.
- Stacking segments vertically.
- User-defined worksheet rows (Phase 12).
- GNU Units' "at precision limit" warning for very large counts (deferred in freeform too).
- Normalizing the source row while it is still the source (for example `15 in` → `1 ft 3 in`).

## Decisions

### D1. A unit list row's cell text is its segment texts joined with `;`

The engine, `WorksheetCellResult`, `WorksheetState`, and `WorksheetSourceEntry` all carry one string per row.  A unit list row uses the same string, holding its segment texts joined with `;` (`"3;3.3700787"`).  Numbers never contain `;`, so the join is unambiguous, and the segment widget splits the text on `;`.

*Why:* no type changes ripple through the state, the equality code, or persistence; saved data needs no migration; and a plain row's text is unchanged.  *Alternative:* a list-valued cell result type.  Cleaner in principle, but it touches every layer for a case only one row kind has.

A joined text whose segment count differs from the row's member count (for example saved data from an older definition) is treated as invalid input: the other rows are cleared, as for any other invalid source.  The row itself shows the saved texts padded or truncated to the member count, so the user can see and fix it.

### D2. A new `UnitListRow` kind; members come from the parser

`WorksheetRowKind` gets a third variant, `UnitListRow`.  The row's `expression` is the unit list as written (`ft;in`, `°;′;″`) or an alias name (`hms`).  The engine calls `parser.parseQuery(expression)`, requires a `UnitListNode` in plain mode, and evaluates each member's expression to a `Quantity`.  A non-plain mode, or a node of another type, makes the row an error with the generic `"error"` label; the predefined-template tests make sure no built-in row hits this.

The UI needs the member texts for the segment units.  The provider exposes them per row through a small helper over the same parser (`UnitListNode.members[i].text`), computed once per template rather than per build.

*Why a new kind rather than detecting `;`:* the row kind is already explicit, and the kind-consistency test checks each kind against `parseQuery`.  A detected kind would also need special handling for aliases, which contain no `;`.

### D3. Source: the sum of the segments

For a unit list source row, the engine splits the text on `;`, parses each segment with `double.tryParse`, treats an empty segment as 0, and computes `base = Σ value_i × member_i`.  If every segment is empty, or any non-empty segment fails to parse (such as a lone `-` while typing), every other row is cleared: the existing rule for empty or invalid input.  Every member must be conformable with the first; otherwise the base cannot be formed and the other rows are cleared.

### D4. Target: plain-mode breakdown, a segment for every member

For a unit list target row, the engine calls `breakDownUnitList(mode: plain)` at the user's precision.  The parts cover only non-zero members, so the engine fills a list with `0` for every member and writes each part's count into its member's slot.  Counts are formatted with `formatValue` at the user's precision and notation.  When the breakdown is negative, every non-zero count is prefixed with `-`, so that adding up the segments with D3 gives the value back.  A dimension mismatch gives `"wrong unit type"`, as for plain rows.

*Alternative:* one sign on the first segment, as freeform's `-3 ft - 3 in` reads.  Rejected because the segments are also inputs: D3 would read `-3 │ 3` as -3 ft + 3 in.

### D5. Normalizing only when another row receives input

This needs no new mechanism.  The provider already preserves the source row's raw text and overwrites only non-source rows.  A keystroke in any segment of a unit list row makes that row the source with its full joined text (the edited segment plus the others as they stand), so the other segments keep their text.  When another row receives input, the unit list row becomes a target and is recomputed (normalized) from the new base.

### D6. The segmented field

A unit list row's input cell holds one widget (`UnitListField`, under `presentation/widgets/`) that draws one outlined box with the same border, height, and padding as a plain row's field.  Inside the box is a horizontal `SingleChildScrollView` holding a `Row` of segments separated by 1 dp `outline` dividers.  Each segment is a borderless, dense `TextField` with right-aligned text and a suffix showing its member unit.  `InputDecorator` normally hides suffix text while a field is empty and unfocused; the segments set `floatingLabelBehavior: always` to keep it visible, which has no other effect because they have no label.

Widths:

- Each segment after the first is as wide as its current text plus its suffix and padding, measured with a `TextPainter` on each change, with a minimum of 48 dp.
- The first segment takes the remaining width when everything fits.  When it doesn't fit, the first segment is also sized to its contents, and the row scrolls.  Giving the spare width to the first segment keeps the right-aligned numbers together at the right of the box; giving it to the last segment would leave a wide gap between the last number and the ones before it.

A `LayoutBuilder` compares the sum of the content widths with the available width.  Widths follow the contents, so dividers move as the user types.  This was preferred over widths fixed from the definition, because a fixed width must budget for the largest possible count and wastes space on every phone.  Right alignment keeps each number next to its divider while the segments grow.

Scrolling:

- The row starts scrolled to the left, so the largest unit is visible.
- When content is clipped on either side, a `ShaderMask` fades the clipped edge, so a clipped segment does not read as a short value.
- When a segment gains focus, it is scrolled into view.  `EditableText` already calls `showOnScreen` on the caret, which propagates through nested scroll views; a widget test confirms it for the horizontal case.

The source-row indicator (2 dp primary border and fill tint) applies to the outer box.  The focused segment has no extra decoration beyond its caret; the outer box shows the focused border, as a plain field does.

*Alternatives considered:* separate boxes per member (inconsistent with plain rows), vertical stacking (rejected by the maintainer), a collapsed summary that expands on tap (an extra tap and a different editing model).

### D7. Unit suffixes and the spacing rule

A segment's suffix is the member text passed through `formatOutputUnit` (so a member such as `1|8 in` shows as `× 1|8 in`, never reading as a mixed number).  It is separated from the number by a space unless the member text contains no letters, digits, or whitespace, as with `°`, `′`, and `″`.

The same rule changes freeform's unit list formatting: `_formatUnitListPart` writes `45°` instead of `45 °`.  One predicate in `quantity_formatter.dart` (`isSymbolUnit`, or similar) serves both.  A rule based only on the text needs no list of symbol units to maintain.

### D8. Copy and transfer

Long-pressing any segment of a unit list row (and the row's "Copy value" semantics action) copies what the segments show, written as freeform output without the leading `= ` and without normalizing:

- Empty segments and segments that are numerically zero are left out.  If all are left out but some segment has text, the result is `0` and the last member.  If all segments are empty, the long press does nothing.
- Each remaining segment is written as its text followed by the member unit, using the spacing rule from D7 and `formatOutputUnit`.  No `1|d` folding is done, because the counts are raw text.
- Parts are joined with ` + `.  A part whose text starts with `-` is joined with ` - ` and its sign is dropped, except for the first part, which keeps its sign.  So `-3 │ -3` copies as `-3 ft - 3 in`, matching freeform.

Plain rows and unit list segments share one widget for the gesture and its semantics action (`CopyValueGesture`).  A text field claims a long press after `kLongPressTimeout` (500 ms) to select text, and a `GestureDetector` around it with the same timeout always loses, because the field's timer starts first.  `CopyValueGesture` uses a `LongPressGestureRecognizer` with a 400 ms timeout, Android's own default, so the copy wins the gesture and the field neither takes focus nor selects text.  Double-tapping still selects text in the field.  A press that starts while the focus is inside the wrapped field is ignored by the copy recognizer, so on the focused field (or focused segment) the long press selects text and shows the text menu.  Other segments of a focused unit list row still copy.

The label long-press, which copies the source row's text into the pressed row, is a no-op when either row is a unit list row.  The texts have different shapes, and inventing a conversion between them would make the gesture do two different things.

### D9. Focus order

Every segment except the last uses `TextInputAction.next`, and submitting moves focus to the following segment of the same row.  The last segment keeps the plain field's current behavior (no input action set).

### D10. Errors

Errors are unreachable with the predefined templates, but the row needs a defined look.  When the row's cell is an error, the segments are empty and the error icon and message are drawn over them, left-aligned in the error color, with the dividers hidden.  When any segment gains focus, the overlay goes away and the segments are shown, so the user types into them as normal.  Every segment's semantics node carries `SemanticsValidationResult.invalid` while the error is shown, and the overlay exposes the "Error" icon label and the message.  The box keeps its normal height.

### D11. Right alignment and the label column

Plain rows switch to `textAlign: TextAlign.right` for values; an error value keeps left alignment next to its icon.  The label column's `ConstrainedBox` drops its 130 dp `minWidth`, so `IntrinsicColumnWidth` sizes it to the widest label of the active worksheet; the existing maximum stays.

The label column moves to the right of the input column: the table's columns are a flexible input column, the 8 dp spacer, and the intrinsic-width label column, with the labels left-aligned.  With the values right-aligned, this puts each number next to the label that names it; with the labels on the left, a short value would sit at the far end of its box from its label.

A plain field has no semantic label of its own: a screen reader names it by the label it read just before.  `RenderTable` gives each row's cells to the row's semantics node, which orders them by position, so the label would now be read after its field.  Each cell therefore carries an `OrdinalSortKey`, 0 for the label and 1 for the input, which restores the label-first reading order.  The keys only order the cells within one row, so they need no row index.

The expression under each label is wrapped in `ExcludeSemantics`, so a screen reader reads only the label.  Read aloud, the expression came out wrong: on a device, TalkBack read the foot-inch row's label cell as "foot-inch, fort in" and the degree-min-sec row's as "degree-min-sec, degree", dropping `′` and `″`.  The label already names the unit in words, so leaving the expression out loses nothing for a screen reader user.

The label cell takes the transfer long press over its whole area, the full column width and row height, rather than only over the painted text.  Its `GestureDetector` is opaque, and the cell uses `TableCellVerticalAlignment.intrinsicHeight`: the label's own height counts toward the row's height, and the cell is then stretched to the full row with the text centered in it.  `fill` would also stretch the cell, but a filled cell does not count toward the row's height, so at large text sizes a label taller than its field would overflow.

### D12. Sorting unit list rows

A unit list row is ordered by the magnitude of its first member.  Among rows of equal magnitude, plain rows come first and unit list rows after them; ties within each group fall back to the expression string, as before.  So `ft;in` comes immediately after `ft`, and `°;′;″` immediately after `degree`.  The explicit rule is needed because the string tie-break alone would put an alias like `hms` before `hr`.  The magnitude-ordering test evaluates the first member for unit list rows and applies this tie rule.

### D13. Accessibility

Each segment's semantics label is the row label and a name for the member (for example "foot-inch, inch").  Its value is the segment text, as for any text field.  Every segment carries the "Copy value" action, which copies the whole row (D8).

The unit after each segment is drawn as the decoration's `suffix` widget, wrapped in `ExcludeSemantics`, rather than as `suffixText`.  Flutter makes suffix text a semantics node of its own, so TalkBack would stop on the unit after every segment and read it again, after the segment's label had already named it.  The decorator gives a suffix widget the same text style it gives suffix text, so the field looks the same.

The member is named by its unit's main name in the unit database, not by its text: a speech engine reads `ft` as "fort" or "featuring", reads `″` as "quote", and skips `′`.  A prefixed unit is named by the prefix's name and the unit's (`kft` → "kilofoot"), and a member that is not a single unit (`1|8 in`) keeps its text.  The main names are not always words (`sec` → `s`, `′` → `arcmin`, `m` → `m`), so this improves most labels without making all of them good.  Naming every member well needs spoken names that the unit database doesn't have; that is left for later.

## Risks / Trade-offs

- [Dividers move as the user types, because widths follow the contents.] → Right alignment keeps the number being read anchored, and only the boundary between segments moves.  Checked on a device and accepted.
- [Sideways scrolling inside a vertically scrolling list can catch the wrong gesture.] → Flutter resolves a mostly-horizontal drag to the inner scroll view and a mostly-vertical drag to the outer one.  None of the four built-in rows should overflow on common phones, so this mainly matters in Phase 12; it is checked on a device anyway.
- [A narrow segment can still hide part of a very large count.] → The segment is sized to its contents, so it widens rather than clips; only the whole row scrolls.
- [The joined-text representation leaks into persistence.] → Saved data is internal to the app, and a saved value whose part count does not fit its row is not restored (see the Migration Plan).
- [Right alignment changes every worksheet's look.] → The README and store screenshots are regenerated as part of the change.
- [The spacing rule changes existing freeform output for symbol members.] → Only lists whose members are symbol-only units are affected, and the new output reads as people write these values.

## Migration Plan

The saved data format does not change, but the saved source is identified by its row **index**.  The new rows are inserted in the middle of Mass, Time, Angle, and Length, so every row after an insertion moves down by one.  A saved source at or after an insertion point would then be restored into the row above its old row:

- Length: a saved `1` in the meter row (old index 6) comes back as `1` in the yard row, and every other row shows the conversion of 1 yd.
- A saved source whose new index is the unit list row itself has one segment text for a list with more members.  D1's rule would treat it as invalid input, which clears every other row and leaves the number in the first segment: the worksheet would look broken.  So a saved value is restored only when its number of `;`-separated parts fits the row it names (one for a plain row, one per member for a unit list row).  A value that does not fit is skipped, and that worksheet opens blank, as if nothing had been saved.

This happens once, on the first launch after the update, and only for those four worksheets.  The values involved are the last numbers typed, not user data of lasting value, so the shift is accepted and no remapping is done.

## Open Questions

None.  These were decided after implementation:

- **Saved source indices after the new rows are inserted.**  The one-time shift described in the Migration Plan is accepted.  It happens once, and only to the last numbers typed into four worksheets.  Two alternatives were considered: remapping the old indices once from a table of the four templates' old row orders, and storing each saved source's row expression and looking rows up by it.  Revisit the expression lookup if row changes become common once worksheets are user-editable (Phase 12).
- **Dividers moving while the user types.**  Acceptable as is, confirmed on a device.  The numbers are right-aligned, so new text only pushes the segments to its left further left.
- **Initial scroll position of an overflowing row.**  The row stays scrolled to the left at first, confirmed on a device.  The first member is always the largest unit, so it is the one to show first.
