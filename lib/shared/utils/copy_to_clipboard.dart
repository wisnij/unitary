import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// The first Android API level (Android 13) that shows its own popup when an
/// app copies text.
const _firstApiLevelWithCopyPopup = 33;

/// Whether an Android device with [androidApiLevel] confirms a copy itself.
///
/// A null level means that the app is not running as a native Android app, or
/// that the level is unknown.
bool systemConfirmsCopy(int? androidApiLevel) =>
    androidApiLevel != null && androidApiLevel >= _firstApiLevelWithCopyPopup;

/// Whether the operating system shows its own confirmation when the app copies
/// text, so that the app must not show one too.
///
/// `main()` overrides this with the value for the current device.  The default
/// is false, so that a copy is always confirmed.
final systemConfirmsCopyProvider = Provider<bool>((ref) => false);

/// Copies [text] to the clipboard, and confirms it with a snackbar unless the
/// operating system does so (see [systemConfirmsCopyProvider]).
void copyToClipboard(BuildContext context, String text) {
  Clipboard.setData(ClipboardData(text: text));
  final container = ProviderScope.containerOf(context, listen: false);
  if (container.read(systemConfirmsCopyProvider)) {
    return;
  }
  ScaffoldMessenger.of(context).showSnackBar(
    SnackBar(
      content: Text('Copied: $text'),
      duration: const Duration(seconds: 2),
    ),
  );
}
