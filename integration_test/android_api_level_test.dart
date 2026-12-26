import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';

import 'package:unitary/shared/utils/android_api_level.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('MainActivity reports the Android API level', (tester) async {
    final apiLevel = await readAndroidApiLevel();

    // Null would mean that the channel in MainActivity did not answer.
    expect(apiLevel, isNotNull);
    // The app's minimum supported level.
    expect(apiLevel, greaterThanOrEqualTo(24));
  });
}
