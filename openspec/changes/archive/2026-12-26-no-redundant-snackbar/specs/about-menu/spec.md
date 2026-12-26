## MODIFIED Requirements

### Requirement: Version entry displays app version
The About screen SHALL display the current app version number (e.g. "0.5.9") as a non-interactive informational tile.  The version SHALL be read at runtime using `package_info_plus`.  Long-pressing the tile SHALL copy the version string to the clipboard and confirm the copy as defined in the `copy-confirmation` capability.

#### Scenario: Version tile shows app version
- **WHEN** the About screen is displayed and `package_info_plus` has resolved
- **THEN** the Version tile subtitle shows the current app version string

#### Scenario: Version unavailable during load
- **WHEN** `package_info_plus` has not yet resolved
- **THEN** the Version tile subtitle shows a loading indicator

#### Scenario: Long-pressing Version tile copies value
- **WHEN** the user long-presses the Version tile
- **THEN** the version string is copied to the clipboard, and the copy is confirmed as defined in `copy-confirmation`

### Requirement: Build entry displays build metadata
The About screen SHALL display build metadata (e.g. "20260315-123456.abc1234") as a non-interactive informational tile.  The metadata SHALL be read from the `BUILD_METADATA` compile-time constant.  The tile SHALL be hidden entirely when no build metadata is set (i.e. when `BUILD_METADATA` is absent or empty).  Long-pressing the tile SHALL copy the metadata string to the clipboard and confirm the copy as defined in the `copy-confirmation` capability.

#### Scenario: Build tile shown when metadata present
- **WHEN** the app was compiled with a non-empty `BUILD_METADATA` dart-define
- **THEN** the Build tile is visible on the About screen displaying that metadata string

#### Scenario: Build tile hidden when metadata absent
- **WHEN** the app was compiled without a `BUILD_METADATA` dart-define
- **THEN** the Build tile is not shown on the About screen

#### Scenario: Long-pressing Build tile copies value
- **WHEN** the user long-presses the Build tile
- **THEN** the build metadata string is copied to the clipboard, and the copy is confirmed as defined in `copy-confirmation`
