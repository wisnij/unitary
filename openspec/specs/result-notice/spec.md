# Result Notice

## Purpose

Defines the shared widget that shows every notice in the freeform result
display, such as the reciprocal conversion notice and the unit list rounding
note, in one consistent style.

## Requirements

### Requirement: Result notices share one widget

The freeform result display SHALL show every notice about how a result was
obtained (such as the reciprocal conversion notice and the unit list rounding
note) through one shared widget, `ResultNotice`.  The widget SHALL take the
notice text and apply the notice style itself, so callers cannot vary it:

- An `Icons.info_outline` icon at size 16 in `colorScheme.tertiary`.
- A 4 dp gap.
- The text at 14 sp in `colorScheme.tertiary`.

Long text SHALL wrap within the available width instead of overflowing.
`ResultDisplay` SHALL NOT build notice lines in any other way.

#### Scenario: Notice shows the icon and text in the tertiary color

- **WHEN** `ResultNotice('reciprocal conversion')` is rendered
- **THEN** an `Icons.info_outline` icon of size 16 and the text
  `reciprocal conversion` at 14 sp are shown, both in `colorScheme.tertiary`

#### Scenario: Long notice text wraps

- **WHEN** `ResultNotice` is rendered with text wider than the available width
- **THEN** the text wraps onto further lines and no overflow is reported

#### Scenario: Both notices use the shared widget

- **WHEN** `ResultDisplay` receives a `ReciprocalConversionSuccess`, and
  separately a `UnitListConversionResult` with a rounding note
- **THEN** each notice line is a `ResultNotice` widget
