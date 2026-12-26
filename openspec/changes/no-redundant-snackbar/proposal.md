## Why

Android 13 (API level 33) and later shows its own popup when an app copies text, with buttons to share or edit the text.  Unitary also shows a snackbar after each copy, so users see two messages, one partly under the other.  Android's guidance is that apps should not show their own copy message on these versions.

## What Changes

- On Android 13 and later, the app no longer shows a snackbar after copying text.  The system popup is the confirmation.
- On older Android versions and on all other platforms, including web, the app still shows the snackbar.
- The snackbar is now the same everywhere: it reads `Copied: <text>` and is shown for 2 seconds.  Until now, the worksheet's snackbar read `Copied <text>` and was shown for 1 second.
- What is copied, and how the user copies it, does not change.

## Capabilities

### New Capabilities

- `copy-confirmation`: when the app shows its own confirmation after copying text, what that confirmation says, and how the app decides.

### Modified Capabilities

- `worksheet-ui`: the confirmation after copying a value follows `copy-confirmation`.
- `worksheet-unit-list-rows`: the confirmation after copying a unit list row follows `copy-confirmation`.
- `unit-entry-detail`: the confirmation after a long-press copy follows `copy-confirmation`.
- `about-menu`: the confirmation after copying the version or build follows `copy-confirmation`.
- `semantic-labels`: a copy started by a semantics action gives the same confirmation as the long press, which may be the system's.

## Impact

- **Dart code**: a new shared copy helper replaces the separate copy code in the worksheet, unit detail, and About screens.  `lib/main.dart` reads the Android API level at startup.
- **Android code**: `MainActivity.kt` gains a small platform channel that returns the API level.
- **Dependencies**: none added.
- **Permissions, stored data, privacy policy**: no change.  The API level is not stored or sent anywhere.
