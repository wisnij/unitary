## MODIFIED Requirements

### Requirement: ResultDisplay renders ReciprocalConversionSuccess with notice, label, and value lines

`ResultDisplay` SHALL render `ReciprocalConversionSuccess` as a column with
four items in order:

1. A `ResultNotice` with the text `reciprocal conversion` (see the
   `result-notice` capability), which shows an `Icons.info_outline` icon and
   the text, both in `colorScheme.tertiary`.
2. The `reciprocalInputLabel` (e.g. `"1 / mph"`) in `colorScheme.primary`,
   same font size as the secondary value line.
3. The `formattedResult` primary value line in `colorScheme.primary`, bold,
   same style as `ConversionSuccess`'s primary line.
4. The `formattedReciprocal` secondary value line in `colorScheme.onSurfaceVariant`,
   same style as `ConversionSuccess`'s secondary line.

The container border color SHALL be `colorScheme.primary`.

#### Scenario: ResultDisplay renders all four lines for ReciprocalConversionSuccess

- **WHEN** `ResultDisplay` receives `ReciprocalConversionSuccess` with label `"1 / mph"`, result `"= 2.2369363 s/m"`, and reciprocal `"= (1 / 0.44704) s/m"`
- **THEN** the widget displays the notice (with info icon), label, result, and reciprocal lines in that order

#### Scenario: Notice line is a ResultNotice

- **WHEN** `ResultDisplay` receives a `ReciprocalConversionSuccess`
- **THEN** the notice line is a `ResultNotice` with the text
  `reciprocal conversion`

#### Scenario: Notice line uses tertiary color with info icon

- **WHEN** `ResultDisplay` receives a `ReciprocalConversionSuccess`
- **THEN** the notice text and leading info icon are both `colorScheme.tertiary`

#### Scenario: Container border uses primary color

- **WHEN** `ResultDisplay` receives a `ReciprocalConversionSuccess`
- **THEN** the container border color is `colorScheme.primary`

#### Scenario: Primary value line uses primary color and bold weight

- **WHEN** `ResultDisplay` receives a `ReciprocalConversionSuccess`
- **THEN** the `formattedResult` line is rendered with `colorScheme.primary` and `FontWeight.w500`
