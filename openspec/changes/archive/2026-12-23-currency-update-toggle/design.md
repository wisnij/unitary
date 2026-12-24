## Context

`UnitaryApp` calls `CurrencyStatusNotifier.maybeRefresh()` once per launch, after the first frame.  That method loads the stored rates and starts a silent fetch if they are missing or at least 24 hours old.  It is the only code path that uses the network without a user action.  Manual refresh is a separate method, `refresh()`, called by the shared refresh button.

User settings are an immutable `UserSettings` value.  `SettingsRepository` stores each field under its own SharedPreferences key, and `SettingsNotifier` updates and saves them.

## Goals / Non-Goals

**Goals:**

- Let the user stop all automatic network requests.
- Keep the current behaviour for everyone who does not change the setting.
- Keep the privacy policy accurate.

**Non-Goals:**

- A configurable update interval, or updates while the app is running.
- Any change to manual refresh, its cooldown, or its error dialog.
- Asking for consent before the first fetch on a new install (see Risks).
- Changing the store listing text, which stays true for the default setting.

## Decisions

### A boolean field, `autoUpdateRates`, defaulting to true

The setting has two states, so `UserSettings` gets a `bool` rather than an enum.  It is stored under the key `autoUpdateRates`.  A missing key loads as true, so existing installs keep their behaviour and need no migration.

### The check lives in `maybeRefresh()`

`maybeRefresh()` reads `settingsProvider` and returns before anything else when the setting is off.  `refresh()` does not read the setting.

*Alternative:* check the setting in `UnitaryApp` before calling `maybeRefresh()`.  Rejected because any later caller of `maybeRefresh()` would have to repeat the check, and forgetting it would break a promise made in the privacy policy.

### Turning the setting on takes effect at the next launch

Changing the switch only saves the setting.  It never starts a fetch, even if the stored rates are old.  This keeps the existing rule that the check runs once per launch, and the refresh button is in the same section for a user who wants new rates now.

*Alternative:* run `maybeRefresh()` when the switch is turned on.  Rejected because it adds a second trigger for little benefit.

### The switch is built in `SettingsScreen`

A `SwitchListTile` goes directly below the existing "Exchange rates" row, with the title "Auto-refresh on startup" and the subtitle "If rates are more than a day old".  Together they state when the update really happens, since the app does not update on a daily schedule.  "Refresh" matches the refresh button in the row above.

It is built in `SettingsScreen` with the other settings controls rather than in `CurrencySettingsSection`, which shows currency status and does not depend on user settings.

### Privacy policy

In "Network access", the policy will say that the automatic request is on by default, that it can be turned off in Settings, and that Unitary then contacts the API only when the user refreshes rates.  In "What Unitary stores", the list of settings gains the new one.  The effective date changes to the date of the edit, as the `privacy-policy` spec requires.

## Risks / Trade-offs

- [On a new install the first launch fetches rates before the user can reach the setting] → Follows from the default being on.  The policy will say so plainly.
- [With updates off, rates can become very old] → The user chose this, and both Settings and the Currency worksheet already show when rates were last updated.
- [The published policy goes live when the change merges, before the release that has the switch] → The existing `privacy-policy` spec accepts this, and the policy text already explains that the bundled and published copies can differ.
- [`currency_provider.dart` now depends on the settings feature, which already depends on currency widgets] → Dart allows this, and there is no cycle between providers: `settingsProvider` does not read any currency provider.
