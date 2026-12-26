import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// Implemented by `MainActivity` in the Android app.
const _platformChannel = MethodChannel('dev.wisnij.unitary/platform');

/// Returns the API level of the Android version that the app runs on, such as
/// 33 for Android 13.
///
/// Returns null when the app is not running as a native Android app, or when
/// the level cannot be read.
Future<int?> readAndroidApiLevel() async {
  // On web, defaultTargetPlatform is the platform of the browser, so it is
  // also Android in a browser on an Android device.
  if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) {
    return null;
  }
  try {
    return await _platformChannel.invokeMethod<int>('getAndroidApiLevel');
  } on PlatformException {
    return null;
  } on MissingPluginException {
    return null;
  }
}
