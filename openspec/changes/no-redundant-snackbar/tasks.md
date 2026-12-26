## 1. Android API level

- [ ] 1.1 Write tests for `readAndroidApiLevel()` in `test/shared/utils/android_api_level_test.dart`, with a mocked channel: returns the reported level on Android; returns null without calling the channel on another platform; returns null on `PlatformException` and on `MissingPluginException`
- [ ] 1.2 Add `readAndroidApiLevel()` in `lib/shared/utils/android_api_level.dart`
- [ ] 1.3 Register the `dev.wisnij.unitary/platform` channel with `getAndroidApiLevel` in `MainActivity.kt`

## 2. Copy helper

- [ ] 2.1 Write tests in `test/shared/utils/copy_to_clipboard_test.dart`: `systemConfirmsCopy` is false for null and 32, and true for 33 and higher; `systemConfirmsCopyProvider` defaults to false; `copyToClipboard` sets the clipboard and shows `Copied: <text>` by default; with the provider overridden to true, it sets the clipboard and shows no snackbar
- [ ] 2.2 Add `systemConfirmsCopy`, `systemConfirmsCopyProvider`, and `copyToClipboard` in `lib/shared/utils/copy_to_clipboard.dart`
- [ ] 2.3 Read the API level in `main()` and override `systemConfirmsCopyProvider`

## 3. Use the helper

- [ ] 3.1 Update the worksheet tests to expect `Copied: <text>`, and add a test to each of the worksheet, unit detail, and About screen test files that a copy shows no snackbar when the system confirms copies
- [ ] 3.2 Replace the copy code in `worksheet_screen.dart`, `unit_entry_detail_screen.dart`, and `about_screen.dart` with `copyToClipboard`, and update the doc comment on the worksheet's `_copyText`

## 4. Verification on Android

- [ ] 4.1 Add an integration test that calls the real channel and checks that it returns an API level of at least 24, the app's minimum
- [ ] 4.2 Run the integration tests on an emulator
- [ ] 4.3 On a device with Android 13 or later, check that copying from each of the three screens shows only the system popup, and that TalkBack announces it
- [ ] 4.4 On an emulator with Android 12L or lower, check that copying still shows the snackbar

## 5. Documentation and final checks

- [ ] 5.1 Update `doc/architecture.md` with the platform channel and the copy helper, and `doc/design_progress.md` with the success-feedback description and a dated entry
- [ ] 5.2 Run `flutter test --reporter failures-only` and `flutter analyze`
