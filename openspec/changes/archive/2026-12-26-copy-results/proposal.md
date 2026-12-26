## Why

The freeform result cannot be copied, although worksheet values, unit details, and the About screen's version all can.  Users who want a result in another app have to type it again.

## What Changes

- Long-pressing the freeform result box copies the primary result to the clipboard.  The primary result is the line shown in the larger font.
- The leading `=`, if there is one, is not copied: `= 3.2808399 ft` is copied as `3.2808399 ft`.
- When the result is a function applied to a value, only the value is copied: `tempC(20)` is copied as `20`.
- The copy is confirmed in the same way as the app's other copy actions.
- Screen reader users get the same copy as a "Copy result" action.
- When the box shows no result (the idle hint, an error, or a function with no available definition), a long press does nothing.

## Capabilities

### New Capabilities

- `result-copy`: copying the primary freeform result with a long press, and which text is copied for each kind of result.

### Modified Capabilities

- `semantic-labels`: the requirement that long-press copy gestures expose a labeled action now also covers the freeform result box.

## Impact

- **Code**: `lib/features/freeform/presentation/widgets/result_display.dart`.  The copy itself uses the existing `copyToClipboard()` helper.
- **Dependencies, stored data, permissions**: no change.
