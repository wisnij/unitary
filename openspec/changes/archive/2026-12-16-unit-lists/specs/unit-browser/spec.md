## MODIFIED Requirements

### Requirement: Browse catalog contents
The browser SHALL display every registered unit, prefix, function, and unit
list alias from the `UnitRepository`, including all aliases.  Each alias SHALL
appear as its own separate row, visually distinguished from primary entries.
The catalog SHALL be built from `UnitRepository.buildBrowseCatalog()`.

A unit list alias SHALL be a `BrowseEntryKind.unitList` entry.  Its dimension,
used by the dimension view, SHALL be the resolved dimension of its first
member.

#### Scenario: Primary unit appears in list
- **WHEN** the browser is open
- **THEN** every primary unit ID registered in the repository has a
  corresponding row in the list

#### Scenario: Alias appears as its own row
- **WHEN** a unit has one or more aliases
- **THEN** each alias is rendered as a separate row showing
  `"<decorated alias> = <primaryId>"` as the title

#### Scenario: Prefix name has trailing dash
- **WHEN** a prefix entry is rendered
- **THEN** the displayed name has a trailing dash (e.g. `"kilo-"`, `"milli-"`)

#### Scenario: Function name includes parameter list
- **WHEN** a function entry with one or more parameters is rendered
- **THEN** the displayed name includes the parameter names in parentheses
  (e.g. `"circlearea(r)"`)

#### Scenario: Functions and prefixes are included
- **WHEN** the browser is open
- **THEN** registered functions and prefixes (including their aliases) also
  appear in the list

#### Scenario: Unit list aliases are included
- **WHEN** the browser is open
- **THEN** every registered unit list alias (e.g. `ftin`, `hms`) appears in
  the list

#### Scenario: Unit list alias is grouped by its first member's dimension
- **WHEN** the dimension view is active
- **THEN** `ftin` appears in the length group and `hms` in the time group

---

### Requirement: Entry row display
Each row SHALL display a title and a one-line summary matching the style of
the conformable-units modal.

The displayed name SHALL be decorated based on entry kind:
- **Prefix entries** — name followed by a trailing dash (e.g. `"kilo-"`)
- **Function entries with parameters** — name followed by a parenthesized
  parameter list (e.g. `"circlearea(r)"`, `"interp(x, x0, x1, y0, y1)"`)
- **All other entries** (including unit list aliases) — name unchanged

The title SHALL be:
- The decorated name for non-alias entries
- `"<decorated name> = <primaryId>"` for alias entries
  (e.g. `"a- = atto"` for the atto alias, `"Np(x) = neper"` for a function alias)

The summary line SHALL be:
- The definition expression for derived units and prefixes (e.g. `4.184 J`)
- `[primitive unit]` for primitive units
- `[function]` for non-piecewise functions
- `[piecewise linear function]` for `PiecewiseFunction` instances
- The definition text for unit list aliases (e.g. `ft;in;1|8 in`)

#### Scenario: Derived unit row
- **WHEN** a derived unit entry is rendered
- **THEN** the summary line shows the unit's definition expression

#### Scenario: Primitive unit row
- **WHEN** a primitive unit entry is rendered
- **THEN** the summary line shows `[primitive unit]`

#### Scenario: Function row
- **WHEN** a non-piecewise function entry is rendered
- **THEN** the summary line shows `[function]`

#### Scenario: Piecewise function row
- **WHEN** a `PiecewiseFunction` entry is rendered
- **THEN** the summary line shows `[piecewise linear function]`

#### Scenario: Unit list row
- **WHEN** the unit list alias `ftin` is rendered
- **THEN** the title is `ftin` and the summary line is `ft;in;1|8 in`
