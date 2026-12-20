## MODIFIED Requirements

### Requirement: Identifier-excluded characters terminate identifier scanning
The following characters SHALL not appear in an identifier and SHALL terminate identifier scanning when encountered. A character in this set that immediately follows an identifier SHALL not be included in the identifier token.

Operator characters (also recognised as tokens by the lexer):
`+`, `-` (and Unicode dash variants `‒` U+2012, `–` U+2013, `−` U+2212), `*`, `·` U+00B7, `×` U+00D7, `⋅` U+22C5, `⨉` U+2A09, `/`, `÷` U+00F7, `|`, `⁄` U+2044, `^`, `(`, `)`, `,`, `;`

Additional excluded characters (not operator tokens, but not valid in unit names):
`[`, `]`, `{`, `}`, `<`, `=`, `>`, `~`

#### Scenario: Plus sign terminates identifier
- **WHEN** the input `meter+second` is lexed
- **THEN** three tokens are produced: identifier `meter`, plus, identifier `second`

#### Scenario: Slash terminates identifier
- **WHEN** the input `km/hr` is lexed
- **THEN** three tokens are produced: identifier `km`, divide, identifier `hr`

#### Scenario: Left parenthesis terminates identifier
- **WHEN** the input `sin(` is lexed
- **THEN** two tokens are produced: identifier `sin`, left-paren

#### Scenario: Semicolon terminates identifier
- **WHEN** the input `ft;in` is lexed
- **THEN** three tokens are produced: identifier `ft`, semicolon, identifier `in`

#### Scenario: Square bracket terminates identifier
- **WHEN** the input `foo[` is lexed
- **THEN** the identifier token `foo` is produced (and `[` is processed separately)

#### Scenario: Equals sign terminates identifier
- **WHEN** the input `a=b` is lexed
- **THEN** the identifier token `a` is produced (and `=` is processed separately)
