## MODIFIED Requirements

### Requirement: Background staleness check
On every app launch, `CurrencyStatusNotifier.maybeRefresh()` SHALL be called
immediately after the repository is ready.  If the automatic rate update
setting is on, and stored rates are absent or `updatedAt` is more than 24 hours
old, a fetch SHALL be triggered automatically.  If the setting is off, no fetch
SHALL be triggered, whatever the age of the stored rates.  The method SHALL return without awaiting the fetch; it SHALL
NOT block app startup or UI rendering.

#### Scenario: Stale rates trigger background fetch
- **WHEN** automatic updates are on, the app launches, and stored rates are more than 24 hours old
- **THEN** a fetch is initiated in the background without blocking the UI

#### Scenario: Fresh rates suppress fetch
- **WHEN** automatic updates are on, the app launches, and stored rates are less than 24 hours old
- **THEN** no fetch is initiated

#### Scenario: Missing rates treated as stale
- **WHEN** automatic updates are on, the app launches, and there are no stored rates
- **THEN** a fetch is initiated immediately in the background

#### Scenario: Network failure preserves existing rates
- **WHEN** a background fetch fails due to a network error
- **THEN** the previously stored rates remain in use and no error is shown to the user

#### Scenario: Setting off suppresses fetch of stale rates
- **WHEN** automatic updates are off, the app launches, and stored rates are more than 24 hours old
- **THEN** no fetch is initiated and the stored rates remain in use

#### Scenario: Setting off suppresses fetch when no rates are stored
- **WHEN** automatic updates are off, the app launches, and there are no stored rates
- **THEN** no fetch is initiated and the compiled fallback rates remain in use

### Requirement: Manual refresh with cooldown
The application SHALL provide a manual refresh control that triggers an
immediate fetch regardless of the 24-hour staleness threshold and of the
automatic rate update setting.  This control
SHALL be a single reusable widget, offered both in the Settings "Currency rates"
section and in the currency worksheet AppBar.  The control SHALL be disabled for
60 seconds after any manual refresh attempt and SHALL show the remaining
cooldown duration while locked out.  An automatic fetch SHALL NOT start the
cooldown.  A spinner SHALL be displayed
while a fetch is in progress.  Because all instances share the same
`currencyStatusProvider` state, the cooldown and in-progress state SHALL be
consistent across every place the control appears.

#### Scenario: Manual refresh triggers fetch
- **WHEN** the user taps the refresh control
- **THEN** a fetch is initiated immediately and a spinner is shown

#### Scenario: Button disabled during cooldown
- **WHEN** the user has started a manual refresh within the last 60 seconds
- **THEN** the refresh control is disabled and displays the remaining cooldown time

#### Scenario: Button re-enabled after cooldown
- **WHEN** 60 seconds have elapsed since the last manual refresh attempt
- **THEN** the refresh control becomes active again

#### Scenario: Cooldown shared across locations
- **WHEN** the user triggers a refresh from one location (e.g. Settings)
- **THEN** the refresh control in the other location (e.g. the currency worksheet AppBar) is simultaneously disabled with the same remaining cooldown

#### Scenario: Manual refresh works with automatic updates off
- **WHEN** automatic updates are off and the user taps the refresh control
- **THEN** a fetch is initiated immediately and the new rates are stored and applied
