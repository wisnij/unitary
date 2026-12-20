## Why

Some quantities are most useful as a sum of units: feet and inches, pounds and
ounces, hours, minutes and seconds.  Today freeform mode converts only to a
single unit expression, so `1.85 m` to feet gives `6.0695538 ft`, and the user
must work out the inches by hand.  GNU Units solves this with *unit lists*
(`ft;in;1|8 in`), and its definitions file already ships 15 named unit lists
(`!unitlist ftin`, `hms`, `dms`, ...).  The importer currently skips those
lines.

## What Changes

- Freeform mode accepts a **unit list** in the "Convert to" field: unit
  expressions separated by `;`, from largest to smallest.  The input is shown
  as whole-number counts of each member, with the remainder on the last
  member (`m` → `ft;in;1|8in` gives `3 ft + 3 in + 2.9606299 × 1|8in`).
- The rounding note and the existing "reciprocal conversion" notice are both
  shown by one new `ResultNotice` widget, so every result notice has the same
  style.
- A trailing `;` repeats the last member, so its whole-number count and its
  fractional remainder are shown separately.  A trailing `;;` rounds the last
  member toward zero and shows a "rounded down to nearest ..." note offset
  from the result.  `;;` goes beyond GNU Units, where the same effect needs
  the `--round` option.
- A part counts as zero, and is left out, when it is too small to show at the
  current precision setting.  Zero parts are skipped wherever they fall; if
  every part is zero the result is `0` of the last member.
- The lexer gains a `SEMICOLON` token.  Unit lists parse only in the "Convert
  to" field; anywhere else a `;` is an error.
- `!unitlist` definitions are imported as **unit list aliases**, registered in
  the unit repository, and usable alone in the "Convert to" field, also with a
  trailing `;` or `;;` (`ftin;`, which GNU Units does not accept).  An alias
  cannot be combined with other units or operations (`ftin;in`, `5 ftin`).
- An alias name entered alone in the "Convert from" field shows its
  definition, in a new `UnitListDefinitionResult`.
- Unit list aliases appear in the unit browser (with a detail page) and in
  predictive completion for both freeform fields.
- The freeform key panel gains a `;` key as its last key.
- `formatSpeech` speaks `+` as "plus" and a `-` with spaces on both sides as
  "minus", so screen readers announce the parts of a sum.
- The members of every unit list, typed or alias, must be conformable with
  the first member and with the input; the alias definitions are checked at
  import time and by a test sweep.
- **BREAKING** (behavior): the alias names now take priority over existing
  parses.  `ftin` was femto-`tin` and `ftin2`/`ftin4`/`ftin8`/`by2` were
  read as exponents (`ftin^2`).  Used inside an expression, these names are
  now an error.

Not in scope: unit lists in worksheets; GNU's "(at 15-digit precision limit)"
warning; GNU's `--show-factor` option.

## Capabilities

### New Capabilities

- `unit-list-conversion`: syntax, evaluation algorithm (whole-number parts,
  remainder modes, zero tolerance, sign handling), result formatting, and the
  freeform result and definition states for unit lists.
- `unit-list-aliases`: importing `!unitlist` definitions, registering and
  looking up unit list aliases in the repository, and the rules for using
  them.
- `result-notice`: one shared widget that shows every notice in the freeform
  result display (the reciprocal conversion notice and the rounding note)
  with one consistent style.

### Modified Capabilities

- `gnu-units-import-pipeline`: `!unitlist` directives produce `unit_list`
  entries that are serialized and generated, instead of being skipped.
- `gnu-units-identifier-chars`: `;` becomes an operator token rather than an
  excluded non-token character.
- `conversion-request-types`: `parseQuery` recognizes unit list aliases and
  unit lists.
- `freeform-keyboard`: the panel has ten keys, with `;` last.
- `semantic-labels`: the `;` key and unit-list completion suggestions get
  spoken labels.
- `predictive-completion`: suggestions include unit list aliases, with their
  own insertion rule.
- `unit-browser`: the catalog includes unit list aliases.
- `unit-entry-detail`: the detail page shows the type and definition of a
  unit list alias.
- `quantity-formatter`: `formatSpeech` speaks `+` as "plus", a spaced `-`
  as "minus", and `;` as "semicolon".
- `result-announcements`: the unit-list states have spoken forms, including
  the rounding note.
- `freeform-history`: the history captures the formatted unit-list result.
- `conformable-units-ui`: the conformable-units button is enabled for a
  unit-list conversion and disabled for a unit-list definition.
- `reciprocal-conversion`: the "reciprocal conversion" notice is shown
  through the shared `ResultNotice` widget.

## Impact

- **Core domain (pure Dart):** `lexer.dart`, `token.dart`, `parser.dart`,
  `ast.dart`, `expression_parser.dart`; a new unit-list model and breakdown
  algorithm; `UnitRepository` (new namespace, collision checks, catalog and
  completion sources); `browse_entry.dart`, `completion_entry.dart`.
- **Import pipeline:** `tool/import_gnu_units_lib.dart`,
  `tool/generate_predefined_units_lib.dart`, and the regenerated
  `assets/units/units.json` and `lib/core/domain/data/predefined_units.dart`.
- **Freeform feature:** `freeform_state.dart`, `freeform_provider.dart`,
  `result_display.dart`, a new `result_notice.dart`, `freeform_screen.dart`
  (key panel), `completion_area.dart`.
- **Browser:** list row and detail page.
- **Shared:** `quantity_formatter.dart` (`formatSpeech`).
- No new dependencies.
