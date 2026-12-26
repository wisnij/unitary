## Context

`ResultDisplay` is a `StatelessWidget` that draws one bordered box for every variant of the sealed `EvaluationResult` type.  Most variants with a result show one line in a larger font (20, or 18 for definitions of functions and unit lists), and some show smaller lines around it, such as a reciprocal, an alias, or a notice.

The box is a live region with one composed spoken label.  Its visible text is excluded from the semantics tree.  In the idle state, the box can be tapped to try an example.

`copyToClipboard()` (`lib/shared/utils/copy_to_clipboard.dart`) copies text and confirms the copy, as the `copy-confirmation` capability defines.

## Goals / Non-Goals

**Goals:**

- Copy the primary result with one gesture, from anywhere in the box.
- Give screen reader users the same action.

**Non-Goals:**

- Copying the smaller lines, or letting the user select part of the text.
- Copying error messages.
- Copying at a higher precision, or in another format, than the one shown.
- A visible copy button.

## Decisions

### One function decides what is copied

A function `primaryResultText(EvaluationResult)` in `result_display.dart` returns the text to copy, or null when there is nothing to copy.  It is an exhaustive `switch` over the sealed type, like `resultSpeechLabel`, so a new variant does not compile until someone decides what it copies.

| Variant | Copied text |
|---|---|
| `EvaluationSuccess`, `ConversionSuccess`, `ReciprocalConversionSuccess`, `UnitDefinitionResult`, `UnitListConversionResult` | `formattedResult`, without a leading `= ` |
| `FunctionConversionResult` | `formattedValue` |
| `FunctionDefinitionResult` | `expression`, or null when it is not available |
| `UnitListDefinitionResult` | `definition` |
| `EvaluationIdle`, `EvaluationError` | null |

Only a `= ` at the very start is removed.

A function conversion copies only the value, because the function name says which scale the value is on, as a unit name would, and the user already chose it: `tempF(68)` converted to `tempC` shows `tempC(20)` and copies `20`.

Alternative considered: put the text to copy in each state class.  Rejected, because which line is primary is a matter of display, and the display widget already decides it.

### Errors are not copyable

An error is not a result, and its message has no line in the larger font.  The placeholder `<not available>`, shown for a function with no definition, is not a result either.

### An ordinary long-press gesture on the whole box

When there is text to copy, the box is wrapped in a `GestureDetector` with `onLongPress`.  The gesture covers the padding as well as the text.  The worksheet's `CopyValueGesture` is not needed: it exists to win against a text field's own long press, and this box contains no text field.

The gesture gives the platform's long-press feedback (`Feedback.forLongPress`), as the worksheet's copy does.

### The semantics action is on the live region's node

The "Copy result" `CustomSemanticsAction` is added to the existing `Semantics` widget that carries the label.  The box remains a single item for a screen reader, and the spoken label does not change.

## Risks / Trade-offs

- [Nothing visible shows that the box can be copied] → Accepted.  The app's other copy gestures work in the same way.
- [The text style and `primaryResultText` could disagree about which line is primary] → A test compares the copied text with the `Text` that has the largest font, for every variant except the function conversion, which has its own test.
- [Copied text can contain characters such as `×`] → It is the text the user sees, and the app's own parser accepts `×`.
