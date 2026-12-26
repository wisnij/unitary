# Copy Confirmation

## Purpose

Defines how a copy to the system clipboard is confirmed to the user: what the
app's own confirmation says, and when the app leaves the confirmation to the
operating system.

## Requirements

### Requirement: Confirmation after copying text

After the app copies text to the system clipboard through one of its own copy actions, it SHALL show a snackbar that reads `Copied: <text>` for 2 seconds, unless the operating system confirms the copy itself.  The operating system SHALL be treated as confirming the copy when the app runs as a native Android app on Android 13 (API level 33) or later.  In that case the app SHALL NOT show a confirmation of its own.

The text SHALL be copied in the same way whether or not the snackbar is shown.

#### Scenario: Android 13 or later

- **WHEN** the user copies text in the native app on Android with API level 33 or higher
- **THEN** the text is written to the clipboard and the app shows no snackbar

#### Scenario: Android 12L or earlier

- **WHEN** the user copies `1 m` in the native app on Android with API level 32 or lower
- **THEN** the text is written to the clipboard and a snackbar reading `Copied: 1 m` is shown

#### Scenario: Other platforms

- **WHEN** the user copies text on any platform other than native Android, including a web browser on an Android device
- **THEN** the text is written to the clipboard and the snackbar is shown

### Requirement: Android API level read at startup

The native Android app SHALL read the device's API level once, before the first frame.  If the API level cannot be read, the app SHALL start normally and SHALL show its own confirmation after each copy.

#### Scenario: API level available

- **WHEN** the native Android app starts
- **THEN** the API level reported by the device decides whether the app shows its own copy confirmation

#### Scenario: API level cannot be read

- **WHEN** the native Android app starts and reading the API level fails
- **THEN** the app starts normally, and copying text shows the snackbar
