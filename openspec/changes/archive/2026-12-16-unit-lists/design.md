## Context

GNU Units can convert a value to a sum of units, written as a *unit list*:
unit expressions separated by `;`, largest first (`ft;in;1|8 in`).  Its
definitions file also names 15 common lists with `!unitlist` lines (`ftin`,
`hms`, `dms`, `usvol`, ...).  Unitary has neither: the lexer lists `;` only
as a character that cannot appear in an identifier, and the importer's
directive `switch` sends `!unitlist` to `default: break`.

This design follows GNU Units (manual chapter 7, "Unit Lists", and section
14.5, "Defining Unit List Aliases"; behaviour checked against GNU Units 2.24)
except where the maintainer chose to differ.  Those choices are marked
**(deviation)**.

The relevant current structure:

```
 "Convert to" text ── Lexer ── Parser.parseQuery() ──► FunctionNameNode
                                                     ► DefinitionRequestNode
                                                     ► ExpressionNode
                                    │
                     FreeformNotifier.evaluate() dispatches on node type
                                    │
                     EvaluationResult (sealed; exhaustive switches in
                     result_display, freeform_history, conformable button)
```

## Goals / Non-Goals

**Goals:**

- Unit lists in the freeform "Convert to" field, in three forms: plain,
  trailing `;`, and trailing `;;`.
- Imported unit list aliases, usable alone in the "Convert to" field, shown
  in the browser, offered by completion, and explained when entered alone in
  the "Convert from" field.
- A breakdown algorithm in pure core Dart that returns structured parts, so
  worksheets can reuse it later.

**Non-Goals:**

- Unit lists in worksheets (a later enhancement).
- GNU's "(at 15-digit precision limit)" warning.  Deferred; see Open
  Questions.
- GNU's `--show-factor` option, and its `--compact` output form.
- Unit lists in the "Convert from" field, or inside other expressions.
- User-defined unit list aliases (they arrive with custom units, Phase 11).

## Decisions

### D1. `;` becomes a `SEMICOLON` token; unit lists are a parser construct

The lexer emits `TokenType.semicolon` for `;`.  The parser splits the token
stream at semicolons rather than the notifier splitting the string.

- Error positions stay correct: a typo in the third member reports its column
  in the full field text.
- `tokenAtCursor` keeps working after a `;`, so completion fires on `ft;inc`.
  Today the lexer throws on `;`, and completion is silent for the whole field.

*Alternative rejected:* splitting the string before lexing.  It is simpler,
but it loses error columns, breaks completion, and puts grammar in the UI
layer.

### D2. Grammar, node type and entry points

```
unitList  = alias terminator?
          | member (";" member)* terminator      -- a list needs at least one ";"
          | member (";" member)+
terminator = ";" | ";;"
member     = expression                          -- any ExpressionNode
```

`parseQuery()` returns a new `UnitListNode` (an `ASTNode`, not an
`ExpressionNode`) when the token stream contains a `SEMICOLON`, or when it is
a lone identifier naming a unit list alias.  The node holds:

- `members`: one `(text, ExpressionNode)` pair per member.  `text` is the
  member's source text, trimmed, and is what the result shows (`1|8in` stays
  `1|8in`; `1|8 in` stays `1|8 in`).
- `mode`: `plain`, `repeatLast` (trailing `;`), or `roundDown` (trailing
  `;;`).
- `aliasName`: the alias name, or null for a typed list.

The lone-alias check runs first in `parseQuery()`, before the function, unit,
and prefix checks.  It compares the identifier token's literal exactly, so it
runs before trailing-digit exponent handling (`ftin2`) and prefix splitting
(`ftin`).

Errors raised while parsing a list:

| Input | Error |
|---|---|
| `ft;;in`, `;ft` | empty unit list member |
| `ft;in;;;` | more than two trailing semicolons |
| `ftin;in`, `ft;ftin` | a unit list alias cannot be combined with other units |
| `tempF;K` | a function name is not a valid member (a call such as `tempF(60)` is valid) |

`parseExpression()` never accepts a list.  A `SEMICOLON` token there gives
"unit lists are only allowed as a conversion target".  In
`_identifierOrFunction()`, an identifier that names a unit list alias raises
an error saying the alias can only be used alone as a conversion target.  This
check also runs before the trailing-digit and prefix handling.

### D3. Alias names take priority over existing parses (deviation)

The probe against the live repository found that four alias names already
mean something, and several more are read differently:

| Name | Today |
|---|---|
| `ftin` | femto + `tin` = 1.187e-13 m³ |
| `ftin2`, `ftin4`, `ftin8` | `ftin^2`, `ftin^4`, `ftin^8` |
| `by2` | `by^2` (an unknown unit) |
| `ftin16`, `ftin32`, `ftin64` | parse error (bare trailing digits) |

GNU Units reads `ftin` as femto-`tin` inside expressions (which is why GNU's
`m` → `ftin;` is a conformability error).  The maintainer chose to make every
use of an alias name in an expression an error.  So `ftin` stops meaning
femto-`tin`; `femtotin` still works.  The proposal marks this as a
behaviour break.

### D4. Unit list aliases are a separate repository namespace

`UnitRepository` gains `registerUnitList(UnitListAlias)` and
`findUnitList(String)`.  `UnitListAlias` holds `id`, `definition` (the
source text, for display), `members` (the member texts), and an optional
`description` (null for every alias today; the supplementary merge can supply
one).

- Lookup is exact: no prefixes, no plural stripping, and no aliases of
  aliases.  This matches functions.
- `registerUnitList` rejects a name that is already a unit name or alias, a
  function name or alias, a prefix name or alias, or another unit list.
  `register`, `registerFunction` and `registerPrefix` reject a name that is
  already a unit list.  No current name collides.
- Aliases are not evaluated when they are registered, so startup cost is
  unchanged.  Evaluation happens on use; a test sweep (D9) checks them all.

*Alternative rejected:* storing aliases as a `Unit` subtype.  Every unit
lookup path (`findUnitWithPrefix`, resolution, caching, conformable search)
would then have to exclude them.

### D5. The breakdown algorithm (pure core Dart)

A pure function in `lib/core/domain/` takes the input `Quantity`, the member
`Quantity`s, the mode, the precision (significant digits), and the set of
dimensionless ids.  It returns a `UnitListBreakdown`:

```
UnitListBreakdown
  negative: bool
  rounded:  bool                  -- a remainder was discarded (roundDown only)
  parts:    List<UnitListPart>
UnitListPart
  memberIndex: int
  count:       double
  isWhole:     bool
```

**Conformability.**  It checks each member against the first member, then
the input against the first member, using the dimensionless stripping that
`_isConversionConformable` uses today.  This logic moves into core so the
notifier and worksheets share it.  These are GNU's two checks, and they give
two different errors.

**Modes reduce to one loop.**  GNU defines a trailing `;` as repeating the
last member.  So `repeatLast` is `plain` with the last member repeated once.
`roundDown` marks every member as whole-only.

```
T = |q| × 10^(−precision)          -- the zero tolerance, in base units
r = |q|
for each member i (value v):
  x = r / v                        -- divides through Quantity (D6)
  if i is the last member and the mode is plain or repeatLast:
     if |x − round(x)| ≤ |x| × 10^(−precision): x = round(x)   -- displays whole
     if r > T: add part (x, whole if snapped)
     r = 0; stop
  n = round(x)
  k = (|x − n| × |v| ≤ T) ? n : trunc(x)  -- snap in both directions
  if k ≠ 0: add whole part (k)
  r = max(0, r − k × v)
  if r ≤ T: r = 0; stop
rounded = (mode is roundDown) and r > 0
if parts is empty: parts = [whole 0 on the last member]
```

**The zero tolerance is relative to the whole value (deviation).**  The
maintainer's rule is that a remainder counts as zero when it is too small to
show at the current precision.  It is measured against the input's
magnitude, not against each part's own display.  The literal per-part reading
("the count displays as a whole number") fails at low precision: at
precision 2 the first count of `12.4 ft` → `ft;in` displays as `12`, which
would discard a 4.8 in remainder.  The code must carry a docstring explaining
this reasoning.  The rule matches GNU in the common cases (`1 ft` →
`in;1|8in` is `12 in`; `2.9999999999 ft` → `ft;in` is `3 ft`).  It differs
only where the remainder is invisible at that precision anyway:
`3.0000000001 ft` → `ft;in` gives `3 ft` where GNU shows
`3 ft + 1.2e-09 in`.

The last member's fractional count is snapped with its own precision, not
with `T`.  `T` can be large compared with a small last member: at
precision 2, `12.4 ft` → `ft;in` has `T` ≈ 0.04 m, and snapping the 4.8 in
remainder with it would show `5 in`.  The fractional count is only marked
whole when it would display as a whole number anyway, which still clears
floating-point dust (`0.25 in` → `in;1|8in` is `2|8in`).

**Zero parts are skipped wherever they fall,** as in GNU (`1.01 ft` →
`ft;in;1|8in` gives `1 ft + 0.96 × 1|8in`).  An all-zero result is
`0 <last member>` in every mode.  For `roundDown` this fills a gap, since GNU
crashes on it.  A nonzero input that rounds down to all zeros is marked
`rounded`, so the notice shows: the whole input was discarded, which is
when the notice matters most.

**Negative values.**  The algorithm works on `|q|` and sets `negative`.  The
display applies the sign to every part (`-3 ft - 3.3700787 in`), as GNU
does.  `roundDown` therefore rounds toward zero, which matches GNU's `-r`.

**Members with zero or negative values** get no special handling (the
maintainer's decision).  A zero member fails with the existing "Division by
zero" error (D6).  Whole counts are rounded toward zero, as in GNU, so a
negative member gives a negative count and the remainder keeps its sign.
The output looks odd but is correct and matches GNU character for character:
`1 m` → `-1 ft;in` is `-3 (-1 ft) + 3.3700787 in`, and `-1 m` → `-1 ft;in`
is `--3 (-1 ft) - 3.3700787 in`.  For positive members, rounding toward zero
is the same as rounding down.

### D6. Division goes through `Quantity`

`double.infinity.truncate()` throws an uncaught `UnsupportedError` in Dart.
Dividing a raw `double` by a zero member would therefore crash the
evaluation, instead of showing an error.  The algorithm divides through
`Quantity` (or the same check), so a zero member surfaces as the existing
`EvalException('Division by zero')`, which the freeform screen already shows
as an error.  A test covers this.

### D7. Formatting lives in the presentation layer

The algorithm returns numbers; `quantity_formatter.dart` gains a function
that turns a breakdown plus member texts into a display string.

| Part | Rule | Example |
|---|---|---|
| whole count k, member text is `1\|d ...` with no `+`, `-`, `^`, or `**`, and 0 < k < d | replace the leading `1` with k | `2\|8in`, `1\|8 in` |
| any other whole count k | `k` + space + `formatOutputUnit(text)` | `3 ft`, `3 × 1 ft`, `2 × 3\|4 cup`, `3 × 1\|2 cup`, `0 × 1\|8 in`, `3 (1\|8 in + 1 mm)`, `2 × 1\|8^2 in` |
| fractional count x | `x` + space + `formatOutputUnit(text)` | `2.9606299 × 1\|8in`, `0.37007874 in` |

- A count is folded into a `1|d` member only when the result is a proper
  fraction (k < d), so the output never shows an improper fraction such as
  `3|2 cup`.  The denominator `d` is the number that follows `1|` in the
  member text.
- A zero count is not folded: `0|8 in` reads oddly, and GNU writes
  `0 * 1|8 in`.
- A member containing `+` or `-` is not folded, because the count must
  multiply the whole member: `3|8 in + 1 mm` would multiply only the first
  term.  GNU writes `3 (1|8 in + 1 mm)`, as `formatOutputUnit` does.
- A member containing `^` or `**` is not folded, because `|` binds more
  tightly than the exponent: `2|8^2 in` is `(2/8)^2 in`, not `2 × (1/8)^2 in`.
  This deviates from GNU, which folds it and so shows the wrong value.
- The operator is `×`, from `formatOutputUnit` (deviation: GNU writes `*`).
  `formatOutputUnit` also parenthesizes a member containing `+` or `-`.
- Counts use `formatValue` with the user's precision and notation.
- Parts are joined with ` + `.  When `negative` is set, the first part gets
  a leading `-` and the separators become ` - `.
- The result line carries the `= ` prefix that `ConversionSuccess` uses.
- The rounding note reads `rounded down to nearest <last member text>`.

### D8. Freeform states and dispatch

Two new `EvaluationResult` subtypes:

- `UnitListConversionResult(formattedResult, roundingNote?)`.  The note is
  null unless `rounded` is set.
- `UnitListDefinitionResult(label, definition)`, for example `ftin =` and
  `ft;in;1|8 in`.  It is kept separate from `FunctionDefinitionResult` on
  purpose, although it renders the same way.

`FreeformNotifier.evaluate()` gains these cases:

| Input node | Output node | Result |
|---|---|---|
| `UnitListNode`, alias, `plain`, and the output is empty | – | `UnitListDefinitionResult` |
| any other `UnitListNode` | – | error: unit lists are only allowed as a conversion target |
| expression | `UnitListNode` | breakdown, then `UnitListConversionResult` |
| `FunctionNameNode` or `DefinitionRequestNode` | `UnitListNode` | not possible: the input is parsed with `parseExpression` when the output is non-empty |

Rendering: the rounding note is shown above the result line by a new shared
`ResultNotice` widget, which the reciprocal conversion notice also uses.
`ResultNotice` takes only the text and applies the notice style itself (an
`info_outline` icon at 16 and 14 sp text, both in the theme's tertiary
colour), so the two notices share one implementation rather than two copies
of the same style, and any later notice gets the same style.  The text wraps
instead of overflowing, since a rounding note carries a member's text and can
be long.  The reciprocal notice is short and does not wrap, so its appearance
does not change.  The result line uses the `ConversionSuccess` primary style,
with no reciprocal line.  The tertiary pairing is already covered by the
contrast test.

The exhaustive switches decide the rest:

- Speech: `Result: <value>.` followed by the note.  The note comes after the
  value, unlike the reciprocal notice, so the value is heard first.
- History: the formatted result without `= `; empty for the definition.
- Conformable button: enabled for the conversion result (the input is an
  ordinary quantity); disabled for the definition result (`ftin` does not
  evaluate as an expression).

### D9. Import, codegen, and validation

- The importer's directive `switch` handles `!unitlist <name> <definition>`
  within active conditional blocks.  It emits a `unit_list` entry (`id`,
  `definition`, `gnuUnitsSource`, `source`), serialized under a new
  `"unitLists"` section of `units.json`.  The continuation lines of `usvol`
  are already joined before the `switch`.
- Import-time checks: the definition contains a `;`, does not end with one
  (GNU never does), has no empty member, and has no member that is another
  alias name.
- Codegen emits `registerUnitLists(UnitRepository repo)`, which
  `withPredefinedUnits()` calls after units, prefixes and functions.
- The `predefined_units_test` evaluation sweep gains a case: every alias
  parses, every member evaluates, and every member is conformable with the
  first.  The typed-list conformability check is exercised by D5's tests.

### D10. Browser, detail page, and completion

- `BrowseEntryKind.unitList`.  The row title is the plain name; the summary
  line is the definition.  The dimension view groups an alias by the
  dimension of its first member (`ftin` under Length, `by2` under
  dimensionless).
- Detail page: type `Unit list`, and a Definition section showing the
  definition text.  There is no Value section, since a list is not a single
  quantity.
- `CompletionEntryKind.unitList`.  Completion shows the plain name and offers
  it in both fields, as it does functions.  The tap inserts the plain name
  with **no** trailing space, so the user can type `;` or `;;` straight after
  it.  Afterwards the completion area still shows the alias, as it does after
  a prefix.  The spoken label is `<name>, unit list`.
- Key panel: `;` is the 10th and last key, with the spoken label "unit list
  separator".  At 360 dp each key is about 34 dp wide, about the width of a
  key in the digit row of a phone keyboard; this was checked on a device.

### D11. `formatSpeech` speaks `+` as "plus", a spaced `-` as "minus", and `;` as "semicolon"

`+` joins the parts of a sum, and ` - ` joins the parts of a negative sum
(`-3 ft - 3 in`).  Screen readers skip both at the default punctuation level,
so without the words a negative result would be heard as "minus 3 ft 3 in".
The words also help existing strings that contain these operators, such as a
parenthesized output unit `(5ft + 1in)` or `(5ft - 1in)`.

Only a `-` with a space on both sides is worded.  A sign attached to a number
(`-3`, `-1.5e+3`) is left alone: screen readers already read it as part of
the number, and wording it would change how every existing negative result is
announced.  An exponent's sign is handled by the exponent rewrite, which runs
first, so `e-6` is still spoken as "to the negative 6".

`;` separates the members of a unit list definition (`hms = hr;min;sec`).
Screen readers skip it at the default punctuation level, so the members
would run together as one product.  It is spoken as "semicolon", the name
screen readers use for it at higher punctuation levels, because the
definition is syntax the user may type.

## Risks / Trade-offs

- [The alias names shadow `ftin` (femto-`tin`) and change how `ftin2` and
  others parse] → Recorded as a breaking change in the proposal.
  `femtotin` still works, and none of these readings is meaningful.
- [Counts above 2^53, such as `lightyear` → `ft;in`, leave a remainder that
  is floating-point noise] → Accepted.  GNU's precision-limit warning is
  deferred.
- [Under scientific or engineering notation, counts read `3e+0 ft`] → This
  follows the user's setting and matches how GNU formats every number with
  one format.  Revisit if it looks wrong in use.
- [The leading sign of a negative result (`-3 ft`) is spoken as whatever the
  screen reader does with a minus sign attached to a number] → Accepted.
  Screen readers usually read it as part of the number, but this has not been
  checked on a device.  The ` - ` separators are worded "minus" (D11), so the
  structure of the sum is heard either way.
- [Ten keys at 360 dp are narrower than 48 dp] → The maintainer will judge it
  on a device.  The existing keys are already narrower than 48 dp and were
  accepted.
- [`T` depends on the precision setting, so the same conversion can show a
  tiny remainder at precision 10 and none at precision 2] → This is the
  intended behaviour: the result never shows more than the precision can
  resolve.

## Migration Plan

No data migration.  Freeform history stores plain strings, so entries that
contain lists need no new format.  `units.json` and `predefined_units.dart`
are regenerated by the existing pre-commit hooks.

## Open Questions

- The "(at 15-digit precision limit)" warning is deferred.  GNU shows it when
  `precision <= floor(log10(count)) + 1` for a count.
- Unit lists in worksheets: the core breakdown is ready for them; the
  worksheet row model and UI are a separate change.
