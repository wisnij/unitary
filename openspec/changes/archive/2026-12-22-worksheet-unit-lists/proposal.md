## Why

Freeform mode can break a value down over a unit list such as `ft;in`, but worksheets can only show one number per row.  Mixed-unit values like 5 ft 3 in, 2 lb 4 oz, 1 hr 30 min, or 45° 30′ are how many people read and write these quantities, so a worksheet should be able to show them and accept them as input.

## What Changes

- A worksheet row can be a **unit list row**: its expression is a unit list, written out (`ft;in`) or given as a unit list alias (`hms`).  A trailing `;` or `;;` terminator is not allowed in a worksheet row.
- A unit list row shows one outlined field divided into **segments**, one per member, each labelled with its member unit.  Every segment but the first is as wide as its contents, and the first segment takes the remaining width.  When the segments don't fit, the row scrolls sideways, with a fade at the clipped edge.
- As a target, a unit list row shows the plain-mode breakdown of the value: zero members show `0`, and when the value is negative every non-zero segment carries the sign.  As the source, the row's value is the sum of its segments, with an empty segment counting as 0.
- Typing in any segment makes the row the source.  The row's other segments keep their text, and the row is normalized only when a different row receives input.  The "next" key moves to the following segment.
- Long-pressing a unit list row's value copies what its segments show, written as freeform output (`3 ft + 3 in`).  The label long-press, which copies the source row's value into another row, is disabled when either row is a unit list row.
- Numbers in **all** worksheet fields are right-aligned.  Error text stays left-aligned.
- The worksheet label column loses its 130 dp minimum width and is sized to the widest label in each worksheet, up to the existing maximum.  It moves to the right of the values, so each right-aligned number sits next to its label.
- Four predefined rows are added: "pound-ounce" `lb;oz` (Mass), "hour-min-sec" `hr;min;sec` (Time), "degree-min-sec" `°;′;″` (Angle), and "foot-inch" `ft;in` (Length).
- In unit list output, the space between a count and its unit is left out when the member text has no letters, digits, or spaces.  Freeform then shows `45° + 30′` instead of `45 ° + 30 ′`, and worksheets use the same rule for segment units.
- The saved source text of a unit list row is its segment texts joined with `;`, in the existing saved field, so no migration is needed.

## Capabilities

### New Capabilities

- `worksheet-unit-list-rows`: how the worksheet engine converts to and from unit list rows, and how a unit list row's segmented field looks and behaves (segments, widths, scrolling, editing, focus order, copy, errors, accessibility).

### Modified Capabilities

- `worksheet-ui`: numbers are right-aligned in every row; the label column has no minimum width and sits to the right of the values; the label long-press transfer is disabled for unit list rows; the value long-press defers to the unit list row rules for those rows.
- `worksheet-templates`: `WorksheetRowKind` gains a third variant for unit list rows; four predefined rows are added; kind consistency and magnitude ordering cover unit list rows.  The predefined template table is also brought up to date with the shipped rows, which had drifted from it.
- `worksheet-persistence`: a unit list source row is saved as its segment texts joined with `;`.
- `unit-list-conversion`: the formatted result leaves out the space before a member whose text has no letters, digits, or spaces.

## Impact

- `lib/features/worksheet/models/worksheet.dart`: new `UnitListRow` kind.
- `lib/features/worksheet/services/worksheet_engine.dart`: unit list rows as source and target.
- `lib/features/worksheet/state/worksheet_provider.dart`: member texts for unit list rows exposed to the UI; the joined-text representation passes through unchanged.
- `lib/features/worksheet/presentation/worksheet_screen.dart`: right alignment, label column width and position, the segmented field (probably a new widget under `presentation/widgets/`), and the long-press changes.
- `lib/features/worksheet/data/predefined_worksheets.dart`: four new rows.
- `lib/shared/utils/quantity_formatter.dart`: spacing rule for symbol units.
- Tests for all of the above; the predefined-template tests gain unit list handling.
- README and store screenshots of worksheets must be regenerated, because right alignment changes every worksheet's look.
- No new dependencies.
