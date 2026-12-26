## Context

Three places copy text to the clipboard: worksheet values (`worksheet_screen.dart`), the unit detail page (`unit_entry_detail_screen.dart`), and the About screen (`about_screen.dart`).  Each has its own code that calls `Clipboard.setData` and then shows a snackbar.

Android 13 added a system popup that appears whenever an app copies text.  Android's [copy and paste guide](https://developer.android.com/develop/ui/views/touch-and-input/copy-paste) strongly recommends that apps show no toast or snackbar of their own from API level 33 on, and that they keep one on API level 32 and lower.  Its example decides by comparing `Build.VERSION.SDK_INT`.

Flutter has no API for the Android API level.  `MainActivity` is currently an empty `FlutterActivity`, and the app has no platform channels of its own.

## Goals / Non-Goals

**Goals:**

- Show exactly one confirmation after a copy on native Android.
- Keep a confirmation on every platform where the system does not provide one.
- Put the copy-and-confirm behavior in one place.

**Non-Goals:**

- Detecting whether the system popup really appeared.  Android has no API for this.
- Detecting the Android version from the web build.
- Changing the text selection menu's own Copy command, which is Flutter's and shows no snackbar.
- Changing the snackbar's colors.

## Decisions

### Decide by Android API level

The snackbar is skipped when the app runs natively on Android with an API level of 33 or higher.  This is the check that Android's guide uses.

### Read the API level through a platform channel

`MainActivity` overrides `configureFlutterEngine` and registers a `MethodChannel` named `dev.wisnij.unitary/platform`, with one method, `getAndroidApiLevel`, which returns `Build.VERSION.SDK_INT`.

Alternatives considered:

- `device_info_plus`: adds a dependency, and collects much more device information, for one number.
- Parsing `Platform.operatingSystemVersion`: on Android it is a build description whose format is not guaranteed.
- Making the whole copy in Kotlin: replaces a working Flutter API for no benefit.

On the Dart side, `readAndroidApiLevel()` returns `Future<int?>`.  It returns null without calling the channel on web or when the platform is not Android.  The web check must come first, because `defaultTargetPlatform` is also Android in a browser on an Android device.  It also returns null on a `PlatformException` or `MissingPluginException`, so a failure never stops the app from starting.

### Read once at startup, and expose the decision as a provider

`main()` awaits `readAndroidApiLevel()` before `runApp`, as it already does for `SharedPreferences`, and overrides `systemConfirmsCopyProvider`, a `Provider<bool>`, with the result of `systemConfirmsCopy(apiLevel)`.  The value cannot change while the app runs, and reading it early lets the copy code stay synchronous.

The provider defaults to `false`, so the snackbar is shown when nothing is known.  This differs from the repository providers, which throw unless overridden: here a safe default exists, and existing tests need no new override.

### One helper: `copyToClipboard(BuildContext context, String text)`

The helper sets the clipboard, then shows the snackbar unless `systemConfirmsCopyProvider` is true.  It reads the provider through `ProviderScope.containerOf(context, listen: false)`, so the unit detail page's `_DetailText`, a `StatelessWidget`, does not need to become a `ConsumerWidget`.

The empty-text check stays in the worksheet, the only caller that can have no text.

The snackbar is unified to `Copied: <text>` for 2 seconds.  Two of the three callers, and the `unit-entry-detail` spec, already use this form.  Parameters to preserve the worksheet's small difference would serve no purpose.

### File layout

- `lib/shared/utils/android_api_level.dart`: the channel call.
- `lib/shared/utils/copy_to_clipboard.dart`: the API level rule, the provider, and the helper.

## Risks / Trade-offs

- [A device maker removes or changes the system popup, so a copy gives no confirmation] → Accepted.  The text is still copied, and this follows Android's guidance.
- [In a browser on Android 13 or later, both messages can still appear] → Accepted.  Browsers do not report the Android version reliably, and hiding the snackbar on all Android browsers would remove the only confirmation on older versions.
- [TalkBack users relied on the snackbar being announced] → Check on a device with Android 13 or later that TalkBack announces the system popup.
- [The channel call adds time before the first frame] → It is one local call that returns a constant, much less work than the `SharedPreferences` read beside it.
- [Unit tests cannot run the Kotlin code] → An integration test on the emulator calls the real channel.
