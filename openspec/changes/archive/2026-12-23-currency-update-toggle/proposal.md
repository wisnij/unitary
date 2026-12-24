## Why

Unitary makes one kind of network request: it fetches exchange rates, and it does so on its own at launch when the stored rates are more than a day old.  A user who does not want the app to use the network without being asked has no way to stop this.

## What Changes

- Add a setting that turns the automatic exchange rate update on or off.  It is on by default, so nothing changes for existing users.
- Show the setting as a switch in the "Currency rates" section of the Settings screen.
- When the setting is off, the app does not fetch rates at launch, however old the stored rates are.  Conversions keep using the stored rates, or the built-in rates if none are stored.
- Manual refresh, from Settings and from the Currency worksheet, works the same whether the setting is on or off.
- Update the privacy policy to say that the automatic request can be turned off, and give the policy a new effective date.

## Capabilities

### New Capabilities

None.

### Modified Capabilities

- `settings`: adds the automatic rate update setting, its default, and its persistence.
- `currency-rates`: the launch-time staleness check fetches only when the setting is on; manual refresh does not depend on the setting.
- `privacy-policy`: the policy must say when the automatic request is made and that the user can turn it off.

## Impact

- **Code**: `UserSettings`, `SettingsRepository`, `SettingsNotifier`, and `SettingsScreen` in `lib/features/settings/`; `CurrencyStatusNotifier.maybeRefresh()` in `lib/features/currency/state/currency_provider.dart`.
- **Stored data**: one new boolean key in SharedPreferences.  No migration.
- **Documents**: `PRIVACY.md` (bundled in the app and published on the project site), `README.md`, `doc/requirements.md`, `doc/architecture.md`, `doc/design_progress.md`.
- **Screenshots**: Settings screenshots in the README and the store listing, where the new switch is visible.
- **Dependencies**: none.
