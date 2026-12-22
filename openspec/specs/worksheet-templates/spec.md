# Worksheet Templates

## Purpose

Defines the data models and predefined template registry for worksheet mode.
Covers `WorksheetRow`, `WorksheetRowKind`, `WorksheetTemplate`, and
`WorksheetOrdering`, along with the full set of 12 predefined conversion
templates.

## Requirements

### Requirement: WorksheetRow model
A `WorksheetRow` SHALL have a display `label` (String), an `expression` (String
parseable by `ExpressionParser`), and a `WorksheetRowKind`.

`WorksheetRowKind` is a sealed class with three variants:
- `UnitRow`: the expression evaluates to a `Quantity`; conversion is
  ratio-based (`value / unitQty.value`).
- `FunctionRow`: the expression is a bare function name registered in
  `UnitRepository`; conversion uses the function's `call()` (forward) and
  `callInverse()` (inverse).
- `UnitListRow`: the expression is a unit list, written out (such as `ft;in`)
  or as a unit list alias name, with no trailing `;` or `;;`; conversion is
  defined in the `worksheet-unit-list-rows` capability.

#### Scenario: UnitRow construction
- **WHEN** a `WorksheetRow` is constructed with kind `UnitRow` and expression `"ft"`
- **THEN** its `label`, `expression`, and `kind` are accessible and `kind` is a `UnitRow`

#### Scenario: FunctionRow construction
- **WHEN** a `WorksheetRow` is constructed with kind `FunctionRow` and expression `"tempC"`
- **THEN** its `kind` is a `FunctionRow`

#### Scenario: UnitListRow construction
- **WHEN** a `WorksheetRow` is constructed with kind `UnitListRow` and expression `"ft;in"`
- **THEN** its `kind` is a `UnitListRow`

### Requirement: WorksheetOrdering enum

A `WorksheetOrdering` enum SHALL exist with exactly three variants:
`magnitude`, `alphabetical`, and `none`.

#### Scenario: WorksheetOrdering variants exist

- **WHEN** the `WorksheetOrdering` enum is inspected
- **THEN** it has exactly the values `magnitude`, `alphabetical`, and `none`

### Requirement: WorksheetTemplate model
A `WorksheetTemplate` SHALL have a unique `id` (String), a display `name`
(String), and a non-empty ordered list of `WorksheetRow` objects.

#### Scenario: Template construction
- **WHEN** a `WorksheetTemplate` is constructed with id `"length"`, name `"Length"`, and a list of rows
- **THEN** its `id`, `name`, and `rows` are accessible

### Requirement: WorksheetTemplate has an ordering field

`WorksheetTemplate` SHALL have an `ordering` field of type `WorksheetOrdering`.

#### Scenario: WorksheetTemplate ordering is accessible

- **WHEN** a `WorksheetTemplate` is constructed with an `ordering` value
- **THEN** its `ordering` field returns that value

### Requirement: Predefined worksheet templates
The application SHALL provide exactly 12 predefined `WorksheetTemplate`
instances accessible via a static registry.  Within each template, rows are
ordered according to the template's `ordering` field.

The 12 templates and their rows:

| Template | id | ordering | Rows (label: expression, kind) |
|----------|-----|----------|-------------------------------|
| Angle | `angle` | `magnitude` | milli-arcsecond: mas, arcsecond: arcsec, second of longitude: seclongitude, arcminute: arcmin, gradian: gon, degree: degree, degree-min-sec: °;′;″ (`UnitListRow`), radian: radian, sextant: sextant, right angle: rightangle, turn: circle — all others `UnitRow` |
| Area | `area` | `magnitude` | sq millimeter: mm^2, sq centimeter: cm^2, sq inch: in^2, sq foot: ft^2, sq yard: yd^2, sq meter: m^2, acre: acre, hectare: ha, sq kilometer: km^2, sq mile: mi^2 — all `UnitRow` |
| Currency | `currency` | `alphabetical` | Australian dollar: AUD, British pound: GBP, Canadian dollar: CAD, Chinese yuan: CNY, Euro: EUR, Hong Kong dollar: HKD, Japanese yen: JPY, Mexican peso: MXN, Singapore dollar: SGD, South Korean won: KRW, Swiss franc: CHF, United States dollar: USD — all `UnitRow`, ordered alphabetically by label |
| Digital Storage | `digital-storage` | `magnitude` | bit: bit, byte: B, kilobyte: kB, kibibyte: KiB, megabyte: MB, mebibyte: MiB, gigabyte: GB, gibibyte: GiB, terabyte: TB, tebibyte: TiB — all `UnitRow` |
| Energy | `energy` | `magnitude` | electron volt: eV, erg: erg, joule: J, small calorie: cal_th, kilojoule: kJ, BTU: BTU, watt-hour: Wh, food Calorie: kcal, kilowatt-hour: kWh, ton of TNT: ton tnt — all `UnitRow` |
| Length | `length` | `magnitude` | micron: µm, millimeter: mm, centimeter: cm, inch: in, foot: ft, foot-inch: ft;in (`UnitListRow`), yard: yd, meter: m, kilometer: km, mile: mi, nautical mile: nmi — all others `UnitRow` |
| Mass | `mass` | `magnitude` | microgram: µg, milligram: mg, gram: g, ounce: oz, pound: lb, pound-ounce: lb;oz (`UnitListRow`), kilogram: kg, stone: stone, short ton: uston, metric ton: t, long ton: brton — all others `UnitRow` |
| Pressure | `pressure` | `magnitude` | pascal: Pa, millibar: mbar, torr: Torr, mm of mercury: mmHg, kilopascal: kPa, inch of mercury: inHg, pound/sq inch: psi, bar: bar, atmosphere: atm, megapascal: MPa — all `UnitRow` |
| Speed | `speed` | `magnitude` | meter/minute: m/min, inch/sec: in/s, km/hour: km/hr, foot/sec: ft/s, mile/hour: mph, knot: knot, meter/sec: m/s, Mach (STP): mach, km/sec: km/s, light speed: c — all `UnitRow` |
| Temperature | `temperature` | `none` | Kelvin: K (`UnitRow`), Celsius: tempC (`FunctionRow`), Fahrenheit: tempF (`FunctionRow`), Rankine: degR (`UnitRow`), Réaumur: tempreaumur (`FunctionRow`), gas mark: gasmark (`FunctionRow`) |
| Time | `time` | `magnitude` | nanosecond: ns, microsecond: µs, millisecond: ms, second: s, minute: min, hour: hr, hour-min-sec: hr;min;sec (`UnitListRow`), day: d, week: wk, year: yr, century: century — all others `UnitRow` |
| Volume | `volume` | `magnitude` | milliliter: mL, teaspoon: tsp, tablespoon: tbsp, fluid ounce: floz, cup: cup, pint: pt, quart: qt, liter: L, gallon: gal, barrel: bbl — all `UnitRow` |

#### Scenario: Registry returns all 12 templates
- **WHEN** the predefined template registry is accessed
- **THEN** it returns exactly 12 templates with distinct ids

#### Scenario: Length template rows
- **WHEN** the `length` template is retrieved from the registry
- **THEN** it has 11 rows with expressions µm, mm, cm, in, ft, ft;in, yd, m, km, mi, nmi; the `ft;in` row is a `UnitListRow` and all others are `UnitRow`

#### Scenario: Mass template rows
- **WHEN** the `mass` template is retrieved from the registry
- **THEN** it has 11 rows with expressions µg, mg, g, oz, lb, lb;oz, kg, stone, uston, t, brton; the `lb;oz` row is a `UnitListRow` and all others are `UnitRow`

#### Scenario: Time template rows
- **WHEN** the `time` template is retrieved from the registry
- **THEN** it has 11 rows with expressions ns, µs, ms, s, min, hr, hr;min;sec, d, wk, yr, century; the `hr;min;sec` row is a `UnitListRow` and all others are `UnitRow`

#### Scenario: Unit list row labels
- **WHEN** the unit list rows of the predefined templates are inspected
- **THEN** their labels are "degree-min-sec" (`°;′;″`), "foot-inch" (`ft;in`), "pound-ounce" (`lb;oz`), and "hour-min-sec" (`hr;min;sec`)

#### Scenario: Temperature template mixed kinds
- **WHEN** the `temperature` template is retrieved from the registry
- **THEN** it has 6 rows: K (`UnitRow`), tempC (`FunctionRow`), tempF (`FunctionRow`), degR (`UnitRow`), tempreaumur (`FunctionRow`), gasmark (`FunctionRow`)

#### Scenario: Speed template compound expressions
- **WHEN** the `speed` template is retrieved from the registry
- **THEN** it contains rows with compound expressions including `"m/min"`, `"in/s"`, `"m/s"`, and `"km/hr"`, as well as `"mach"`, `"km/s"`, and `"c"` (speed of light)

#### Scenario: Energy template small and food calories
- **WHEN** the `energy` template is retrieved from the registry
- **THEN** the row with expression `"cal_th"` has label `"small calorie"` and the row with expression `"kcal"` has label `"food Calorie"`

#### Scenario: Digital storage template SI and IEC units interleaved
- **WHEN** the `digital-storage` template is retrieved from the registry
- **THEN** it has 10 rows with SI decimal units (kB, MB, GB, TB) interleaved with IEC binary units (KiB, MiB, GiB, TiB) in magnitude order: bit, B, kB, KiB, MB, MiB, GB, GiB, TB, TiB

### Requirement: Each row's kind is consistent with its expression as parsed by the registry

For every row in every predefined template, the `kind` field SHALL be consistent
with how `ExpressionParser.parseQuery(row.expression)` classifies the expression
against the live `UnitRepository`:

- `FunctionNameNode` → row kind SHALL be `FunctionRow`
- `UnitListNode` → row kind SHALL be `UnitListRow`, and the node's mode SHALL be plain (no trailing `;` or `;;`)
- Any other node type (`DefinitionRequestNode`, any `ExpressionNode`) → row kind SHALL be `UnitRow`

#### Scenario: UnitRow expression resolves to a non-function node

- **WHEN** `parseQuery` is called with the `expression` of a `UnitRow` from any predefined template
- **THEN** the result is neither a `FunctionNameNode` nor a `UnitListNode`

#### Scenario: FunctionRow expression resolves to a FunctionNameNode

- **WHEN** `parseQuery` is called with the `expression` of a `FunctionRow` from any predefined template
- **THEN** the result IS a `FunctionNameNode`

#### Scenario: UnitListRow expression resolves to a plain UnitListNode

- **WHEN** `parseQuery` is called with the `expression` of a `UnitListRow` from any predefined template
- **THEN** the result IS a `UnitListNode` whose mode is plain

### Requirement: Templates with ordering `alphabetical` are in label order

For any predefined template with `ordering == WorksheetOrdering.alphabetical`, rows SHALL be in non-decreasing order by their `label` field (case-sensitive lexicographic order).

#### Scenario: Alphabetical-ordered template rows are in label order

- **WHEN** the rows of a template with `ordering: alphabetical` are inspected
- **THEN** the `label` values are in non-decreasing lexicographic order from first to last row

### Requirement: Templates with ordering `magnitude` are in ascending quantity order

For any predefined template with `ordering == WorksheetOrdering.magnitude`, each row SHALL have a magnitude: for a `UnitListRow`, the `Quantity` value of its first member; for any other row, the `Quantity` value of its expression, from `ExpressionParser.evaluate`.  The magnitudes SHALL be in non-decreasing order.

When two adjacent rows have the same magnitude, a row that is not a `UnitListRow` SHALL come before a `UnitListRow`.  When both rows are of the same group, their expression strings SHALL be in non-decreasing lexicographic order.  So a unit list row comes immediately after the row whose unit is its first member.

#### Scenario: Magnitude-ordered template rows are in ascending quantity order

- **WHEN** the magnitude of each row in a template with `ordering: magnitude` is computed
- **THEN** the sequence of magnitudes is non-decreasing from first to last row

#### Scenario: Equal-magnitude rows are ordered by expression string

- **WHEN** two adjacent rows of the same group (both `UnitListRow`, or neither) in a `magnitude`-ordered template have the same magnitude
- **THEN** the earlier row's expression string is lexicographically ≤ the later row's expression string

#### Scenario: Unit list row follows its first member's row

- **WHEN** the `length` template is inspected
- **THEN** the `ft;in` row comes immediately after the `ft` row

#### Scenario: Unit list row follows a plain row regardless of expression string

- **WHEN** a plain row and a unit list row in a `magnitude`-ordered template have the same magnitude
- **THEN** the plain row comes first, even when the unit list row's expression string is lexicographically smaller (for example `hms` and `hr`)

### Requirement: Angle template rows

The `angle` template SHALL contain exactly the following 11 rows
(`ordering: magnitude`): `mas`, `arcsec`, `seclongitude`, `arcmin`,
`gon`, `degree`, `°;′;″`, `radian`, `sextant`, `rightangle`, `circle`.  The
`°;′;″` row SHALL be a `UnitListRow`; all others SHALL be `UnitRow`.

#### Scenario: Angle template expressions

- **WHEN** the `angle` template is retrieved from the registry
- **THEN** it has 11 rows with expressions (in order): `mas`, `arcsec`, `seclongitude`, `arcmin`, `gon`, `degree`, `°;′;″`, `radian`, `sextant`, `rightangle`, `circle`

#### Scenario: Angle template row kinds

- **WHEN** the `angle` template is retrieved from the registry
- **THEN** the `°;′;″` row has kind `UnitListRow` and every other row has kind `UnitRow`

### Requirement: Volume template rows

The `volume` template SHALL contain exactly the following expressions
(`ordering: magnitude`): `mL`, `tsp`, `tbsp`, `floz`, `cup`, `pt`, `qt`,
`L`, `gal`, `bbl` — all `UnitRow`.

#### Scenario: Volume template expressions

- **WHEN** the `volume` template is retrieved from the registry
- **THEN** its rows contain all of: `mL`, `tsp`, `tbsp`, `floz`, `cup`, `pt`, `qt`, `L`, `gal`, `bbl`

### Requirement: Pressure template rows

The `pressure` template SHALL contain exactly the following expressions
(`ordering: magnitude`): `Pa`, `mbar`, `Torr`, `mmHg`, `kPa`, `inHg`,
`psi`, `bar`, `atm`, `MPa` — all `UnitRow`.

#### Scenario: Pressure template expressions

- **WHEN** the `pressure` template is retrieved from the registry
- **THEN** its rows contain all of: `Pa`, `mbar`, `mmHg`, `Torr`, `kPa`, `inHg`, `psi`, `bar`, `atm`, `MPa`
