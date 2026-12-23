## ADDED Requirements

### Requirement: Automatic rate update setting

The "Currency rates" section SHALL contain a switch, titled "Update automatically", that turns the automatic exchange rate update on or off.  Its description SHALL say that the update happens when the app starts, if the rates are over a day old.  The default SHALL be on.  Changing the switch SHALL NOT itself start a rate fetch.

#### Scenario: Default state

- **WHEN** the Settings screen is displayed and the user has never changed the automatic update setting
- **THEN** the "Update automatically" switch is on

#### Scenario: User turns automatic updates off

- **WHEN** the switch is on and the user taps it
- **THEN** the current automatic update setting is off and the switch shows off

#### Scenario: User turns automatic updates on again

- **WHEN** the switch is off, the stored rates are more than 24 hours old, and the user taps the switch
- **THEN** the current automatic update setting is on and no fetch is started

## MODIFIED Requirements

### Requirement: Settings persist across sessions

Each change to a setting SHALL be saved to local storage on the device, and the app SHALL load the saved settings when it starts.

#### Scenario: Round trip preserves all settings

- **WHEN** settings with non-default precision, notation, theme, evaluation mode, and automatic rate update are saved and then loaded
- **THEN** the loaded settings equal the saved settings

#### Scenario: Changed setting survives a restart

- **WHEN** the user changes a setting and the app is restarted
- **THEN** the setting has the changed value after the restart

### Requirement: Missing or unrecognized stored values fall back to defaults

When a stored setting is missing, the app SHALL use the default for that setting and SHALL keep the stored values of the other settings.  When the stored notation, theme, or evaluation mode is not a recognized value, the app SHALL use the default for that setting.

#### Scenario: No stored settings

- **WHEN** settings are loaded and nothing has been stored
- **THEN** the loaded settings are precision 8, automatic notation, system theme, real-time evaluation, and automatic rate updates on

#### Scenario: Partially stored settings

- **WHEN** settings are loaded and only the precision has been stored, with the value 4
- **THEN** the loaded precision is 4 and the other settings have their defaults

#### Scenario: Unrecognized stored notation

- **WHEN** settings are loaded and the stored notation is not a recognized value
- **THEN** the loaded notation is automatic

#### Scenario: Unrecognized stored theme

- **WHEN** settings are loaded and the stored theme is not a recognized value
- **THEN** the loaded theme is system

#### Scenario: Unrecognized stored evaluation mode

- **WHEN** settings are loaded and the stored evaluation mode is not a recognized value
- **THEN** the loaded evaluation mode is real-time
