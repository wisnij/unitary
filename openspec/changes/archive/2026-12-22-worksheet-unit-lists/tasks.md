## 1. Symbol unit spacing

- [x] 1.1 Write tests for a symbol-unit predicate in `quantity_formatter.dart` (true for `°`, `′`, `″`; false for `ft`, `1|8 in`, `min`, and text containing a space)
- [x] 1.2 Implement the predicate
- [x] 1.3 Write tests for `formatUnitListResult` with symbol members (`45.5 degree` → `= 45° + 30′`, `1.5 arcsec` → `= 1.5″`), and confirm the existing formatting tests still pass
- [x] 1.4 Use the predicate in `_formatUnitListPart` to leave out the space before symbol members

## 2. Row model and templates

- [x] 2.1 Add `UnitListRow` to `WorksheetRowKind` in `worksheet.dart`, with a model test
- [x] 2.2 Update the kind-consistency test in `predefined_worksheets_test.dart`: `UnitListNode` (plain mode) ↔ `UnitListRow`, and `UnitRow` expressions are not unit lists
- [x] 2.3 Update the magnitude-ordering test: a unit list row's magnitude is its first member's value; among equal magnitudes, plain rows come before unit list rows, then expression order
- [x] 2.4 Update the template tests for the new rows (Length, Mass, Time, and Angle row lists, kinds, and the four labels)
- [x] 2.5 Add the four rows to `predefined_worksheets.dart`: "foot-inch" `ft;in` after `ft`, "pound-ounce" `lb;oz` after `lb`, "hour-min-sec" `hr;min;sec` after `hr`, "degree-min-sec" `°;′;″` after `degree`

## 3. Engine

- [x] 3.1 Write engine tests for a unit list source: sum of segments, empty segment as 0, all empty clears, incomplete number clears, negative segments, wrong segment count clears
- [x] 3.2 Write engine tests for a unit list target: breakdown into segments, zero members as `0`, zero in the middle, sign on every non-zero segment, `"wrong unit type"` on a dimension mismatch, round trip through a source
- [x] 3.3 Write engine tests for invalid unit list rows: a trailing `;` or a non-list expression gives `"error"`; an alias (`hms`) works
- [x] 3.4 Implement unit list parsing in `worksheet_engine.dart` (`parseQuery`, require a plain `UnitListNode`, evaluate members)
- [x] 3.5 Implement the unit list source (base from joined segment texts)
- [x] 3.6 Implement the unit list target (plain-mode `breakDownUnitList`, a slot per member, signs, joined text)
- [x] 3.7 Add a helper that returns a unit list row's member texts, and expose it through the worksheet provider, computed once per template

## 4. State and persistence

- [x] 4.1 Write provider tests: a keystroke in a unit list row keeps its other segments; the row is recomputed when another row receives input; a restored unit list source (`"5;3"`) recomputes the other rows
- [x] 4.2 Write a repository round-trip test for a joined unit list source text
- [x] 4.3 Make any provider changes the tests need (the joined-text design should need few or none)

## 5. Plain-row UI changes

- [x] 5.1 Write widget tests: numeric values and typed text are right-aligned; error text is left-aligned
- [x] 5.2 Right-align numeric values in plain rows and keep error text left-aligned
- [x] 5.3 Write widget tests for the label column: a short-label template's column is narrower than 130 dp; long labels still truncate at the 12 em limit; all fields are equally wide
- [x] 5.4 Drop the 130 dp minimum label width
- [x] 5.5 Write widget tests for the label long-press: a no-op when the pressed row or the source row is a unit list row; plain-to-plain transfer unchanged
- [x] 5.6 Disable the label long-press transfer for unit list rows

## 6. Segmented field

- [x] 6.1 Write widget tests for the segmented field: one box with a segment per member; units with and without the space; `× 1|8 in` for fraction members; same height as a plain row; source border on the outer box
- [x] 6.2 Write widget tests for segment widths: segments after the first sized to their contents with a 48 dp minimum; the first segment takes the remainder; a trailing segment widens as the user types
- [x] 6.3 Write widget tests for scrolling: an overflowing row (a narrow screen, or a five-member list) starts at the left with a fade on the right; fades on both edges partway; a focused clipped segment is scrolled into view; no fade when the segments fit
- [x] 6.4 Write widget tests for editing and focus: a keystroke in a segment sends the joined text; "next" moves to the following segment; the last segment has the plain field's input action
- [x] 6.5 Write widget tests for copy: target row, zero segments left out, unnormalized source, negative row, symbol units, all zero, all empty
- [x] 6.6 Write widget tests for errors and semantics: the error drawn over empty segments with the icon; focus reveals the segments; error height; invalid state on every segment; segment labels ("foot-inch, in"); the "Copy value" action on every segment
- [x] 6.7 Implement `UnitListField` in `presentation/widgets/unit_list_field.dart`: outer box, horizontal scroll view, dividers, segment text fields with suffixes, content-based widths
- [x] 6.8 Implement the edge fades, initial scroll position, and focus order
- [x] 6.9 Implement copy, the error overlay, and segment semantics
- [x] 6.10 Use `UnitListField` for unit list rows in `worksheet_screen.dart`, with per-segment controllers kept in sync with the state the way plain rows are

## 7. Verification

- [x] 7.1 Run `flutter test --reporter failures-only` and `flutter analyze`, and check that coverage stays above the CI floor
- [x] 7.2 Check on a device: the four new rows on a phone, typing in segments, dividers moving while typing, sideways scrolling inside the vertical list (use a temporary longer list), right alignment in every worksheet
- [x] 7.3 Check with TalkBack: segment labels, the copy action, moving between segments, and each row label read before its field
- [x] 7.4 Decide the open questions in `design.md` (saved source indices after the new rows; whether dividers moving while typing is acceptable)

## 8. Documentation and screenshots

- [x] 8.1 Regenerate the README and store screenshots with `tool/take_screenshots.sh`
- [x] 8.2 Update the README's worksheet section to mention unit list rows
- [x] 8.3 Update `doc/architecture.md` (row kinds and the engine) and add an entry to `doc/design_progress.md`
