## MODIFIED Requirements

### Requirement: Per-template source values are persisted across sessions
The app SHALL save each template's source-row index and source-row text to
persistent storage whenever the user edits a worksheet row.  For a unit list
source row, the saved text SHALL be the row's segment texts joined with `;`,
in the same field as a plain row's text.  On next launch, each template's
most-recently-entered value SHALL be restored and the conversion engine SHALL
re-derive all other rows from that source.

#### Scenario: Source value restored on launch
- **WHEN** the user has typed "5 ft" into row 2 of the Length worksheet and restarts the app
- **THEN** the Length worksheet reopens with "5 ft" in row 2 and all other rows showing the corresponding converted values

#### Scenario: Unit list source restored on launch
- **WHEN** the user has typed `5` and `3` into the segments of the Length worksheet's `ft;in` row and restarts the app
- **THEN** the saved text is `"5;3"`, the row reopens showing `5` and `3`, and all other rows show the conversion of 5 ft 3 in

#### Scenario: Multiple template values restored independently
- **WHEN** the user has edited both the Length and Mass worksheets before restarting
- **THEN** each worksheet reopens with its own previously-entered source value

#### Scenario: Unedited templates start blank after restore
- **WHEN** the user has never edited the Energy worksheet
- **THEN** the Energy worksheet opens with all rows blank

#### Scenario: Engine error on restore does not crash the app
- **WHEN** a persisted source expression is invalid (e.g. references a unit that no longer exists)
- **THEN** the affected row shows an error string and all other rows in that template are blank; the app remains functional
