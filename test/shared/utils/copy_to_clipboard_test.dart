import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:unitary/shared/utils/copy_to_clipboard.dart';

import '../../helpers/pump_app.dart';

void main() {
  group('systemConfirmsCopy', () {
    test('is false when the API level is unknown', () {
      expect(systemConfirmsCopy(null), isFalse);
    });

    test('is false up to Android 12L (API level 32)', () {
      expect(systemConfirmsCopy(24), isFalse);
      expect(systemConfirmsCopy(32), isFalse);
    });

    test('is true from Android 13 (API level 33)', () {
      expect(systemConfirmsCopy(33), isTrue);
      expect(systemConfirmsCopy(36), isTrue);
    });
  });

  test('systemConfirmsCopyProvider defaults to false', () {
    final container = ProviderContainer();
    addTearDown(container.dispose);

    expect(container.read(systemConfirmsCopyProvider), isFalse);
  });

  group('copyToClipboard', () {
    late List<String?> copied;

    setUp(() {
      copied = [];
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(SystemChannels.platform, (call) async {
            if (call.method == 'Clipboard.setData') {
              copied.add((call.arguments as Map)['text'] as String?);
            }
            return null;
          });
    });

    tearDown(() {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(SystemChannels.platform, null);
    });

    final button = Scaffold(
      body: Builder(
        builder: (context) => TextButton(
          onPressed: () => copyToClipboard(context, '1 m'),
          child: const Text('copy'),
        ),
      ),
    );

    testWidgets('copies the text and shows a snackbar for 2 seconds', (
      tester,
    ) async {
      await pumpApp(tester, button);
      await tester.tap(find.text('copy'));
      await tester.pump();

      expect(copied, ['1 m']);
      expect(find.text('Copied: 1 m'), findsOneWidget);
      expect(
        tester.widget<SnackBar>(find.byType(SnackBar)).duration,
        const Duration(seconds: 2),
      );
    });

    testWidgets('shows no snackbar when the system confirms the copy', (
      tester,
    ) async {
      await pumpApp(
        tester,
        button,
        overrides: [systemConfirmsCopyProvider.overrideWithValue(true)],
      );
      await tester.tap(find.text('copy'));
      await tester.pump();

      expect(copied, ['1 m']);
      expect(find.byType(SnackBar), findsNothing);
    });
  });
}
