## MODIFIED Requirements

### Requirement: Entry type
The detail page SHALL display the entry's type in a "Type" section that
appears immediately after the Aliases section (or after the Name section when
there are no aliases).

The type label SHALL be:
- `"Primitive unit"` for a non-dimensionless `PrimitiveUnit`
- `"Primitive unit (dimensionless)"` for a `PrimitiveUnit` with
  `isDimensionless == true`
- `"Derived unit"` for a `DerivedUnit` that is not a `PrefixUnit`
- `"Prefix"` for a `PrefixUnit`
- `"Piecewise linear function"` for a `PiecewiseFunction`
- `"Function"` for any other `UnitaryFunction`
- `"Unit list"` for a `UnitListAlias`

#### Scenario: Type shown for primitive unit
- **WHEN** the detail page is opened for a non-dimensionless primitive unit
- **THEN** the type section shows `"Primitive unit"`

#### Scenario: Type shows dimensionless qualifier
- **WHEN** the detail page is opened for a primitive unit with
  `isDimensionless == true`
- **THEN** the type section shows `"Primitive unit (dimensionless)"`

#### Scenario: Type shown for derived unit
- **WHEN** the detail page is opened for a derived unit
- **THEN** the type section shows `"Derived unit"`

#### Scenario: Type shown for prefix
- **WHEN** the detail page is opened for a prefix entry
- **THEN** the type section shows `"Prefix"`

#### Scenario: Type shown for piecewise function
- **WHEN** the detail page is opened for a `PiecewiseFunction`
- **THEN** the type section shows `"Piecewise linear function"`

#### Scenario: Type shown for non-piecewise function
- **WHEN** the detail page is opened for any other function
- **THEN** the type section shows `"Function"`

#### Scenario: Type shown for unit list alias
- **WHEN** the detail page is opened for the unit list alias `ftin`
- **THEN** the type section shows `"Unit list"`

#### Scenario: Type section appears after Aliases
- **WHEN** the entry has aliases
- **THEN** the Type section appears below the Aliases section

---

### Requirement: Definition display
The detail page SHALL display the entry's definition in a definition section,
except for primitive units which have no definition section.

- For a `PrimitiveUnit` no definition section is shown (the type label is
  sufficient).
- For a `DerivedUnit` (including `PrefixUnit`) the definition SHALL show the
  unit's expression string.
- For a `DefinedFunction` or `BuiltinFunction` the definition SHALL show the
  function signature followed by the forward expression:
  `name(param1, param2) = expression`.  For `BuiltinFunction` where no
  expression string exists the body SHALL read `[builtin function]`.
- For a `PiecewiseFunction` the definition SHALL show the control-point table
  directly (no text label).
- For a `UnitListAlias` the definition SHALL show the alias's definition text
  (e.g. `ft;in;1|8 in`).  No Value section is shown for a unit list alias.

#### Scenario: Primitive unit has no definition section
- **WHEN** the detail page is opened for a primitive unit
- **THEN** no definition section is rendered

#### Scenario: Derived unit definition
- **WHEN** the detail page is opened for a derived unit
- **THEN** the definition section shows the unit's expression (e.g. `4.184 J`)

#### Scenario: Defined function definition
- **WHEN** the detail page is opened for a `DefinedFunction`
- **THEN** the definition section shows `name(params) = <forward expression>`
  (e.g. `tempC(x) = x + 273.15`)

#### Scenario: Piecewise function definition
- **WHEN** the detail page is opened for a `PiecewiseFunction`
- **THEN** the definition section shows the control-point table

#### Scenario: Unit list alias definition
- **WHEN** the detail page is opened for the unit list alias `hms`
- **THEN** the definition section shows `hr;min;sec`
- **AND** no Value section is rendered
