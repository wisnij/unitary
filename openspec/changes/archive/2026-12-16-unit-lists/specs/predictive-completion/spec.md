## MODIFIED Requirements

### Requirement: Token detection
The system SHALL detect a completion token only when the cursor is positioned
immediately at the end of an identifier.  It does this by running the existing
`Lexer` on the full expression text, finding the `identifier` token (if any)
whose character range spans the cursor offset, and checking that the cursor
offset equals the token's end position.  What constitutes a valid identifier
character is defined solely by the lexer; the completion feature SHALL NOT
duplicate that logic.  If the cursor is mid-identifier, in whitespace, in an
operator, or in a number (including scientific-notation letters such as the `e`
in `1e10`), no token is detected and no suggestions SHALL be shown.  Tokens
shorter than 2 characters SHALL also be suppressed to avoid excessive visual
noise.  If the expression cannot be lexed at all, no token is detected.

#### Scenario: Cursor at end of a partial identifier
- **WHEN** the expression text is `"5 kilo"` and the cursor is at offset 6 (after `kilo`)
- **THEN** the detected token has prefix `"kilo"` and start=2

#### Scenario: Cursor at end of an identifier after a semicolon
- **WHEN** the expression text is `"ft;inc"` and the cursor is at offset 6 (after `inc`)
- **THEN** the detected token has prefix `"inc"` and start=3

#### Scenario: Cursor mid-identifier — no token detected
- **WHEN** the expression text is `"kilogram"` and the cursor is at offset 4 (after `kilo`)
- **THEN** no token is detected (the cursor is not at the end of the identifier)

#### Scenario: Cursor in whitespace
- **WHEN** the expression text is `"5 km"` and the cursor is at offset 1 (the space)
- **THEN** no token is detected

#### Scenario: Cursor after an operator
- **WHEN** the expression text is `"5*km"` and the cursor is at offset 1 (after `*`)
- **THEN** no token is detected

#### Scenario: Scientific-notation exponent not treated as identifier
- **WHEN** the expression text is `"1e10"` and the cursor is at offset 2 (after `e`)
- **THEN** no token is detected (the lexer produces a single `number` token for `1e10`)

#### Scenario: Cursor at start of identifier — no token detected
- **WHEN** the expression text is `"km"` and the cursor is at offset 0
- **THEN** no token is detected (the cursor is not at the end of any identifier)

#### Scenario: Single-character token suppressed
- **WHEN** the expression text is `"5 k"` and the cursor is at offset 3 (after `k`)
- **THEN** no token is detected (token is shorter than 2 characters)

### Requirement: Suggestion computation
The system SHALL compute a ranked list of identifier completions for a given
prefix string by searching the unit repository.  Candidates are drawn from unit
primary IDs and aliases, function primary IDs and aliases, named prefix
primary IDs and aliases, and unit list alias names.  Matching is
case-insensitive: a candidate matches when its name **contains** the query as a
substring (case-insensitive).  Results SHALL be returned in two ordered tiers:

1. **Prefix matches**: candidates whose name starts with the query, sorted alphabetically (case-insensitive)
2. **Infix matches**: candidates whose name contains (but does not start with) the query, sorted alphabetically (case-insensitive)

Primary IDs and aliases are interleaved within each tier (alphabetical order only; no primary-before-alias sub-sorting).

#### Scenario: Prefix matches primary IDs and aliases
- **WHEN** `suggestCompletions("kil")` is called
- **THEN** the result includes both `"kilo"` (a prefix primary ID) and `"kilogram"` (a unit alias for `kg`) in the prefix-match tier, sorted alphabetically
- **NOTE** `"kilometer"` is not a registered unit primary ID — it is synthesised at lookup time from the prefix `kilo` and unit `m` and does not appear in `_unitLookup`

#### Scenario: Infix matches appear after prefix matches
- **WHEN** `suggestCompletions("ring")` is called
- **THEN** the result includes `"ringsize"` (prefix match, starts with `"ring"`) before `"euringsize"` and `"jpringsize"` (infix matches, contain `"ring"` but do not start with it)

#### Scenario: Case-insensitive matching
- **WHEN** `suggestCompletions("KM")` is called
- **THEN** the result includes `"km"` (matched case-insensitively)

#### Scenario: Empty prefix returns empty list
- **WHEN** `suggestCompletions("")` is called
- **THEN** the result is empty

#### Scenario: No matches returns empty list
- **WHEN** `suggestCompletions("zzz")` is called
- **THEN** the result is empty

#### Scenario: Functions appear in results
- **WHEN** `suggestCompletions("tem")` is called
- **THEN** the result includes `"tempC"`, `"tempF"`, and `"tempK"` (function IDs)

#### Scenario: Unit list aliases appear in results
- **WHEN** `suggestCompletions("ftin")` is called
- **THEN** the result includes `"ftin"`, `"ftin16"`, and `"ftin2"`, each with
  the unit list kind

### Requirement: Tap-to-insert
The system SHALL replace the currently detected token in the focused expression
field with a kind-specific insertion string when the user taps a suggestion
chip.  The insertion string differs by entry kind:

- **Unit**: `name` followed by a single space (e.g. `"km "`) so the cursor
  clears the token and the user can immediately type the next part of the
  expression.
- **Prefix**: the plain `name` with no trailing character (e.g. `"kilo"`); the
  display dash is not inserted.
- **Function**: `name` followed by `(` (e.g. `"tempC("`); the cursor lands
  inside the call so the user can type the argument.
- **Unit list**: the plain `name` with no trailing character (e.g. `"ftin"`),
  so the user can type a `;` or `;;` terminator directly after it.

After insertion the text cursor SHALL be placed immediately after the last
inserted character.  The completion area SHALL then show the suggestions for
the new text and cursor position, which for a unit insertion means none.
Evaluation SHALL be re-triggered according to the current evaluation mode
settings (real-time or on-submit) as if the user had typed the completed text.
Focus SHALL be restored to the text field after a suggestion is selected.

#### Scenario: Unit token replaced — trailing space appended
- **WHEN** the expression is `"5 kilo"`, the cursor is after `"kilo"`, and the user taps the unit suggestion `"kilogram"`
- **THEN** the expression becomes `"5 kilogram "` (with a trailing space) and the cursor is placed at offset 12

#### Scenario: Partial token mid-expression replaced
- **WHEN** the expression is `"3 kg + 2 gra"` and the cursor is after `"gra"`, and the user taps the unit suggestion `"gram"`
- **THEN** the expression becomes `"3 kg + 2 gram "` (trailing space) and the cursor is at offset 14

#### Scenario: Unit list token replaced with no trailing character
- **WHEN** the "Convert to" expression is `"ftin1"`, the cursor is at the end, and the user taps the unit list suggestion `"ftin16"`
- **THEN** the expression becomes `"ftin16"` and the cursor is at offset 6

#### Scenario: Suggestions cleared after a unit insertion
- **WHEN** the user taps a unit suggestion
- **THEN** the completion area shows no suggestions

#### Scenario: Evaluation triggered after insertion (real-time mode)
- **WHEN** the evaluation mode is real-time and the user taps a suggestion
- **THEN** evaluation is scheduled (with the normal debounce) using the updated expression text

#### Scenario: Focus returns to the field
- **WHEN** the user taps a suggestion for the focused field
- **THEN** that field has focus afterwards and the cursor is after the inserted text
