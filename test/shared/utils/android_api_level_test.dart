import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:unitary/shared/utils/android_api_level.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const channel = MethodChannel('dev.wisnij.unitary/platform');
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  late List<String> calls;

  void mockChannel(Object? Function() respond) {
    messenger.setMockMethodCallHandler(channel, (call) async {
      calls.add(call.method);
      return respond();
    });
  }

  setUp(() {
    calls = [];
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
  });

  tearDown(() {
    debugDefaultTargetPlatformOverride = null;
    messenger.setMockMethodCallHandler(channel, null);
  });

  group('readAndroidApiLevel', () {
    test('returns the level that Android reports', () async {
      mockChannel(() => 34);

      expect(await readAndroidApiLevel(), 34);
      expect(calls, ['getAndroidApiLevel']);
    });

    for (final platform in TargetPlatform.values) {
      if (platform == TargetPlatform.android) {
        continue;
      }
      test('returns null without a channel call on ${platform.name}', () async {
        debugDefaultTargetPlatformOverride = platform;
        mockChannel(() => 34);

        expect(await readAndroidApiLevel(), isNull);
        expect(calls, isEmpty);
      });
    }

    test('returns null when the platform reports an error', () async {
      mockChannel(() => throw PlatformException(code: 'error'));

      expect(await readAndroidApiLevel(), isNull);
      expect(calls, ['getAndroidApiLevel']);
    });

    test('returns null when the channel is not implemented', () async {
      expect(await readAndroidApiLevel(), isNull);
    });
  });
}
