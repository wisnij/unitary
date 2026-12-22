# Worksheet Persistence

## Purpose

Persist the user's active worksheet template selection and per-template source
values across app sessions using SharedPreferences, so the worksheet screen
resumes in the same state the user left it.

## Requirements

### Requirement: Active worksheet is persisted across sessions
The app SHALL save the active worksheet template ID to persistent storage
whenever the user switches templates, and SHALL restore that template as the
active template on next launch.  The active worksheet is optional: when no
template has been selected, or the persisted selection is absent or
unrecognised, no worksheet SHALL be active on launch (the screen presents the
worksheet-selection affordance defined by the worksheet-ui capability).  There
is no longer any hard-coded fall-back to the Length template.

#### Scenario: Active template restored on launch
- **WHEN** the user has previously selected the "Mass" worksheet and restarts the app
- **THEN** the worksheet screen opens showing the "Mass" template

#### Scenario: No worksheet active when no persisted selection
- **WHEN** the app is launched for the first time (no persisted data)
- **THEN** no worksheet is active and the worksheet screen presents the
  worksheet-selection affordance

#### Scenario: No worksheet active when persisted ID is unrecognised
- **WHEN** the persisted template ID does not match any registered template
- **THEN** no worksheet is active and the worksheet screen presents the
  worksheet-selection affordance

### Requirement: Per-template source values are persisted across sessions
The app SHALL save each template's source-row index and source-row text to
persistent storage whenever the user edits a worksheet row.  For a unit list
source row, the saved text SHALL be the row's segment texts joined with `;`,
in the same field as a plain row's text.  On next launch, each template's
most-recently-entered value SHALL be restored and the conversion engine SHALL
re-derive all other rows from that source.  A saved text whose number of
`;`-separated parts does not match the row it names SHALL NOT be restored: a
plain row takes one part, and a unit list row one part per member.  A saved
row index outside the template SHALL NOT be restored either.  A template
whose saved value is not restored SHALL open with all rows blank.

#### Scenario: Source value restored on launch
- **WHEN** the user has typed "5 ft" into row 2 of the Length worksheet and restarts the app
- **THEN** the Length worksheet reopens with "5 ft" in row 2 and all other rows showing the corresponding converted values

#### Scenario: Unit list source restored on launch
- **WHEN** the user has typed `5` and `3` into the segments of the Length worksheet's `ft;in` row and restarts the app
- **THEN** the saved text is `"5;3"`, the row reopens showing `5` and `3`, and all other rows show the conversion of 5 ft 3 in

#### Scenario: Saved value that does not fit its row
- **WHEN** a saved Length source names the `ft;in` row with the text `"100"`, as happens when a value saved on the yard row is restored after the `ft;in` row was inserted above it
- **THEN** the Length worksheet opens with all rows blank

#### Scenario: Saved unit list value on a plain row
- **WHEN** a saved Length source names the meter row with the text `"5;3"`
- **THEN** the Length worksheet opens with all rows blank

#### Scenario: Multiple template values restored independently
- **WHEN** the user has edited both the Length and Mass worksheets before restarting
- **THEN** each worksheet reopens with its own previously-entered source value

#### Scenario: Unedited templates start blank after restore
- **WHEN** the user has never edited the Energy worksheet
- **THEN** the Energy worksheet opens with all rows blank

#### Scenario: Engine error on restore does not crash the app
- **WHEN** a persisted source expression is invalid (e.g. references a unit that no longer exists)
- **THEN** the affected row shows an error string and all other rows in that template are blank; the app remains functional

### Requirement: Worksheet persistence uses no new package dependencies
The persistence mechanism SHALL use SharedPreferences (already a project
dependency).  No additional packages SHALL be introduced for this feature.

#### Scenario: No new dependencies after feature implementation
- **WHEN** the feature is implemented
- **THEN** `pubspec.yaml` lists no packages that were not present before this change
