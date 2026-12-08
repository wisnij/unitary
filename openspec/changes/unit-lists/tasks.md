## 1. Lexer: SEMICOLON token

- [ ] 1.1 Write lexer tests: `ft;in` and `in;;` produce semicolon tokens with correct columns; `;` terminates an identifier
- [ ] 1.2 Add `TokenType.semicolon` (with a `///` doc comment), emit it for `;`, and move `;` from the excluded-character group to the operator group in `lexer.dart`

## 2. Unit list model and repository namespace

- [ ] 2.1 Write tests for `UnitListAlias` and for `registerUnitList`/`findUnitList`: exact lookup, no plural stripping, no prefix splitting
- [ ] 2.2 Write collision tests in both directions: unit list against unit, prefix, function, and unit list names and aliases
- [ ] 2.3 Implement `UnitListAlias` (id, definition, members, optional description) and the repository namespace with collision checks in `registerUnitList`, `register`, `registerPrefix`, and `registerFunction`

## 3. Parser: UnitListNode

- [ ] 3.1 Write parser tests for the three modes, single-member lists (`in;`), member text trimming, function-call members, and the error cases (`ft;;in`, `;ft`, `ft;in;;;`, `tempF;K`, `ftin;in`, `ft;ftin`), including error columns measured from the full text
- [ ] 3.2 Write `parseQuery` tests: a lone alias, an alias with `;` and `;;`, alias priority over prefix splitting (`ftin`) and over trailing-digit exponents (`ftin2`)
- [ ] 3.3 Write `parseExpression` tests: a `SEMICOLON` gives the "only allowed as a conversion target" error; an alias name inside an expression (`5 ftin`, `ftin`) gives the "can only be used alone" error
- [ ] 3.4 Add `UnitListNode` (members as text and expression pairs, mode, alias name) to `ast.dart`, and implement the list parsing and alias checks in `parser.dart` and `expression_parser.dart`

## 4. Breakdown algorithm (pure core Dart)

- [ ] 4.1 Write breakdown tests for every scenario in the "Unit list breakdown algorithm" requirement: the three modes, early stop, skipped middle and leading zeros, floating-point dust, snapping upward, the precision 2 cases, zero input, the all-zero round-down case, negative input, and the zero-valued member error
- [ ] 4.2 Write conformability tests: a member against the first member, and the input against the first member, with different messages, ignoring dimensionless units
- [ ] 4.3 Move the dimensionless-aware conformability check into core so the notifier and the breakdown share it
- [ ] 4.4 Implement `UnitListBreakdown`, `UnitListPart`, and the breakdown function, dividing through `Quantity`, with a docstring explaining why the zero tolerance is relative to the whole input

## 5. Result formatting and speech

- [ ] 5.1 Write formatter tests: `1|` folding (including a count of 1, and no folding when the count is equal to or greater than the denominator: `2 × 1|2 cup`, `3 × 1|2 cup`), other numerators (`2 × 3|4 cup`), the `×` operator through `formatOutputUnit`, negative joining, the `= ` prefix, and the rounding note text
- [ ] 5.2 Implement the unit-list formatting function in `quantity_formatter.dart`
- [ ] 5.3 Write `formatSpeech` tests for `+` → "plus" and a spaced ` - ` → "minus" (`= -3 ft - 3 in` → `equals -3 ft minus 3 in`); check that the `+` and `-` of an exponent (`1.5e+3`, `2.0e-6`) are not worded, and that a sign attached to a number (`-3`, `-1.5e+3`) is left unchanged
- [ ] 5.4 Add `+` and the spaced ` - ` to the `formatSpeech` rewrites, and update its doc comment

## 6. Freeform states and evaluation

- [ ] 6.1 Write notifier tests for every `evaluate` scenario in the `unit-list-conversion` and `unit-list-aliases` specs (conversions, alias equivalence, definition, and errors)
- [ ] 6.2 Add `UnitListConversionResult` and `UnitListDefinitionResult` to `freeform_state.dart`, and update `conformableBrowseEnabled`
- [ ] 6.3 Add the unit-list dispatch cases to `FreeformNotifier.evaluate()`, using the user's precision for the zero tolerance
- [ ] 6.4 Update `_extractResult` for history, with tests for both new states
- [ ] 6.5 Write `ResultNotice` tests: the 16-size `info_outline` icon and 14 sp text, both in `colorScheme.tertiary`, and long text wrapping without overflow
- [ ] 6.6 Implement `ResultNotice` in `lib/features/freeform/presentation/widgets/result_notice.dart`, and switch the reciprocal conversion notice in `result_display.dart` to it, with a test that the reciprocal notice line is a `ResultNotice`
- [ ] 6.7 Write `ResultDisplay` tests: the rounding note as a `ResultNotice` above the result, the result line alone when there is no note, and the definition layout
- [ ] 6.8 Render both new states in `result_display.dart`, and add their spoken forms to `resultSpeechLabel` (note after the value), with tests

## 7. Import pipeline and generated data

- [ ] 7.1 Write importer tests: a `!unitlist` entry, continuation joining (`usvol`), skipping in an inactive block, and the four definition errors (no `;`, trailing `;`, empty member, member naming another alias)
- [ ] 7.2 Handle `!unitlist` in `tool/import_gnu_units_lib.dart`, and serialize the entries under `"unitLists"`, with serializer tests
- [ ] 7.3 Write codegen tests for `registerUnitLists`, and implement it in `tool/generate_predefined_units_lib.dart`; call it from `withPredefinedUnits()`
- [ ] 7.4 Regenerate `assets/units/units.json` and `lib/core/domain/data/predefined_units.dart`
- [ ] 7.5 Add the alias sweep to `predefined_units_test.dart`: every alias parses, its members evaluate, and they are conformable with the first member; also check all 15 names are registered and `usvol` has all 11 members

## 8. Browser and detail page

- [ ] 8.1 Write catalog tests: unit list entries, the summary line, and grouping by the first member's dimension (`ftin` under length, `hms` under time)
- [ ] 8.2 Add `BrowseEntryKind.unitList` and include unit lists in `buildBrowseCatalog()`
- [ ] 8.3 Write detail-page tests: type `Unit list`, the definition section, and no Value section
- [ ] 8.4 Implement the unit-list branch of the detail page and the browse row

## 9. Completion and key panel

- [ ] 9.1 Write `suggestCompletions` tests that include unit lists (`ftin` matches `ftin`, `ftin16`, `ftin2`), and token-detection tests after a semicolon (`ft;inc`)
- [ ] 9.2 Add `CompletionEntryKind.unitList` and unit lists to `suggestCompletions`
- [ ] 9.3 Write completion-area tests: plain-name display, insertion with no trailing character, and the "ftin, unit list" semantic label
- [ ] 9.4 Implement the unit-list display, insertion, and label in `completion_area.dart`
- [ ] 9.5 Write key panel tests: ten keys with `;` last, inserting `;`, and the "unit list separator" label
- [ ] 9.6 Add `;` to `freeformKeyPanelSymbols` and `freeformKeyPanelLabels`

## 10. Documentation and verification

- [ ] 10.1 Update `doc/architecture.md` (unit lists in the parser, repository, and pipeline sections) and the README's freeform feature tour with a unit-list example
- [ ] 10.2 Add a dated entry to `doc/design_progress.md`, recording the deviations from GNU Units and the deferred precision-limit warning
- [ ] 10.3 Run `flutter test --reporter failures-only` and `flutter analyze`, and fix any failures
- [ ] 10.4 Ask the maintainer to try the ten-key panel (about 34 dp per key) on a real device
