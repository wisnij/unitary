## RENAMED Requirements

- FROM: `### Requirement: Symbol panel contains exactly the nine expression syntax buttons`
- TO: `### Requirement: Symbol panel contains exactly the ten expression syntax buttons`

## MODIFIED Requirements

### Requirement: Symbol panel contains exactly the ten expression syntax buttons

The symbol panel SHALL contain exactly the following buttons in order:
`^`, `*`, `/`, `|`, `+`, `-`, `~`, `(`, `)`, `;`.  The `~` button inserts the
inverse operator (same lexical role as `|`).  The `;` button inserts the unit
list separator.

#### Scenario: Panel contents

- **WHEN** the symbol panel is visible
- **THEN** it displays exactly ten buttons labelled `^`, `*`, `/`, `|`, `+`, `-`,
  `~`, `(`, `)`, `;` in that order

#### Scenario: Semicolon button inserts a semicolon

- **WHEN** the "Convert to" field contains `ft` with the cursor at the end
- **AND** the user taps the `;` button
- **THEN** the field contains `ft;` with the cursor after `;`
