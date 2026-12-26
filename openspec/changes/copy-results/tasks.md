## 1. Text to copy

- [x] 1.1 Write tests for `primaryResultText` in `result_display_test.dart`: the expected text for every `EvaluationResult` variant, with only the value for a function conversion; null for idle, error, and a function definition with no expression; only a leading `= ` is removed
- [x] 1.2 Add `primaryResultText` to `result_display.dart` as an exhaustive `switch`

## 2. Gesture and semantics action

- [x] 2.1 Write widget tests: a long press on the text or on the padding copies the primary result and shows the confirmation; for every variant with a result except the function conversion, the copied text matches the `Text` with the largest font, apart from a leading `= `; a long press while idle, on an error, or on `<not available>` copies nothing; tapping an idle example still works
- [x] 2.2 Write semantics tests: "Copy result" is exposed on the live region's node and copies the result; it is absent for idle and error; the spoken label does not change
- [x] 2.3 Add the long-press gesture, with long-press feedback, and the semantics action to `ResultDisplay`

## 3. Screen-level check

- [x] 3.1 Add a test in `freeform_screen_test.dart`: evaluate a conversion, long-press the result, and check the clipboard, and that the fields and the focus do not change

## 4. Documentation and final checks

- [x] 4.1 Add a dated entry to `doc/design_progress.md`
- [x] 4.2 Run `flutter test --reporter failures-only` and `flutter analyze`
- [ ] 4.3 On a phone, check that a long press copies the result, and that TalkBack offers "Copy result"
