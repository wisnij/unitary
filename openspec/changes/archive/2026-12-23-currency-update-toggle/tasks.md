## 1. Setting

- [x] 1.1 Write tests for `autoUpdateRates`: default, `copyWith`, equality, hash code, and `toString` in `user_settings_test.dart`; round trip, default when nothing is stored, and default when only other keys are stored in `settings_repository_test.dart`; `updateAutoUpdateRates` changes and saves the setting in `settings_provider_test.dart`
- [x] 1.2 Add `autoUpdateRates` to `UserSettings` and `SettingsRepository`, and `updateAutoUpdateRates` to `SettingsNotifier`

## 2. Launch-time check

- [x] 2.1 In `currency_provider_test.dart`, supply a settings repository to the test container and write tests: with the setting off, `maybeRefresh()` does not fetch when rates are stale or when none are stored; with the setting off, `refresh()` still fetches, stores the rates, and increments the repository version
- [x] 2.2 Make `maybeRefresh()` return early when the setting is off, and update its doc comment and the `CurrencyStatusNotifier` class doc comment

## 3. Settings screen

- [x] 3.1 Write widget tests in `settings_screen_test.dart`: the "Auto-refresh on startup" switch is on by default; tapping it turns the setting off and saves it; tapping it again turns the setting on without starting a fetch, with stale stored rates; the refresh button stays enabled when the setting is off
- [x] 3.2 Add the `SwitchListTile` below `CurrencySettingsSection` in `SettingsScreen`, and update the screen's doc comment

## 4. Privacy policy

- [x] 4.1 Update `PRIVACY.md`: the automatic request is on by default, runs on the first launch of a new installation, and can be turned off in Settings, after which only a manual refresh makes the request; add the setting to the list of stored settings; set the effective date to the date of the edit

## 5. Documentation and verification

- [x] 5.1 Update the currency parts of `README.md`, `doc/requirements.md`, and `doc/architecture.md`, and add an entry to `doc/design_progress.md`
- [x] 5.2 Update the Purpose sections of `openspec/specs/settings/spec.md` and `openspec/specs/currency-rates/spec.md` to mention the setting
- [x] 5.3 Regenerate the screenshots with `tool/take_screenshots.sh`, and keep the new Settings images for each set in which the switch is visible
- [x] 5.4 Run `flutter test --reporter failures-only` and `flutter analyze`
