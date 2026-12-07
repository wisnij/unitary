## ADDED Requirements

### Requirement: Unit list alias parsing

The importer library SHALL parse a `!unitlist <name> <definition>` directive,
inside an active conditional block, into a `unit_list` entry with the `id`,
the `definition` (the remaining text, after continuation joining, comment
stripping, and whitespace normalization), `gnuUnitsSource`, and `source`.  A
`!unitlist` directive inside an inactive block SHALL produce no entry.

The importer SHALL report an error for a definition that does not contain
`;`, that ends with `;`, that has an empty member, or that has a member equal
to another unit list alias name.

#### Scenario: Unit list directive produces an entry

- **WHEN** the input contains `!unitlist hms hr;min;sec`
- **THEN** a `unit_list` entry is produced with id `hms` and definition
  `hr;min;sec`

#### Scenario: Continued unit list directive is joined

- **WHEN** a `!unitlist usvol` line ends with `\` and its definition continues
  on the next line
- **THEN** the entry's definition contains every member from both lines

#### Scenario: Inactive block is skipped

- **WHEN** a `!unitlist` directive appears inside an inactive `!var` block
- **THEN** no entry is produced

#### Scenario: Definition without a semicolon is rejected

- **WHEN** the input contains `!unitlist bad ft`
- **THEN** the importer reports an error

#### Scenario: Definition referring to another alias is rejected

- **WHEN** the input contains `!unitlist hms hr;min;sec` and
  `!unitlist time year;day;hms`
- **THEN** the importer reports an error

### Requirement: Unit list code generation

The codegen library SHALL emit a `registerUnitLists(UnitRepository repo)`
function in `predefined_units.dart` that registers a `UnitListAlias` for each
entry in the `"unitLists"` section of `units.json`, with its id, definition,
member texts, and description (when present after the supplementary merge).

#### Scenario: Unit list entries are generated

- **WHEN** `units.json` contains a `"unitLists"` entry `hms` with definition
  `hr;min;sec`
- **THEN** the generated `registerUnitLists` registers an alias `hms` with
  members `hr`, `min`, and `sec`

#### Scenario: Unit list entries are not unit registrations

- **WHEN** `units.json` contains `"unitLists"` entries
- **THEN** no `repo.register(...)` call is emitted for them

## MODIFIED Requirements

### Requirement: Serialize parsed entries to JSON
The importer library SHALL serialize a list of parsed GNU entries into a JSON
map with four sections: `"units"`, `"prefixes"`, `"unitLists"`, and
`"unsupported"`. The output SHALL contain only importer-owned fields; no
pass-through fields (description, aliases, category) are included.

#### Scenario: Parsed entries are placed in the correct section
- **WHEN** `entriesToJson()` is called with a list of entries
- **THEN** prefix-namespace entries (whose source name ended with `-`) appear
  under `"prefixes"`, `unit_list` entries appear under `"unitLists"`,
  unsupported entries appear under `"unsupported"`, and all other entries
  (including piecewise and defined_function) appear under `"units"`

#### Scenario: Importer-owned fields are included
- **WHEN** an entry of any type is serialized
- **THEN** the output includes `type`, `gnuUnitsSource`, and `source`
  (`file` + `line`)
- **AND** `definition` is included for all types except `"unsupported"`,
  `"piecewise"`, and `"defined_function"`
- **AND** `isDimensionless` is included for `"primitive"` entries
- **AND** `target` is included for `"alias"` entries
- **AND** `reason` is included for `"unsupported"` entries
- **AND** `outputUnit`, `noerror`, and `points` are included for `"piecewise"`
  entries; `yMin` and `yMax` are not serialized (they are recomputed by the
  `PiecewiseFunction` constructor from `points`)
- **AND** `params`, `forward`, `inverse` (if non-null), `domainUnits`,
  `domainBounds`, `rangeUnit` (if non-null), `rangeBounds` (if non-null), and
  `noerror` are included for `"defined_function"` entries

#### Scenario: Pass-through fields are not emitted
- **WHEN** `entriesToJson()` produces output
- **THEN** the output does not contain `description`, `aliases`, or `category`
  fields
