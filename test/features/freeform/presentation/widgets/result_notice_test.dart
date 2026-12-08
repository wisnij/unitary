import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:unitary/features/freeform/presentation/widgets/result_notice.dart';

void main() {
  Widget wrap(Widget child, {double width = 400}) => MaterialApp(
    home: Scaffold(
      body: Center(
        child: SizedBox(width: width, child: child),
      ),
    ),
  );

  group('ResultNotice', () {
    testWidgets('shows the info icon and text in the tertiary color', (
      tester,
    ) async {
      await tester.pumpWidget(
        wrap(const ResultNotice('reciprocal conversion')),
      );
      final colorScheme = Theme.of(
        tester.element(find.byType(ResultNotice)),
      ).colorScheme;

      final icon = tester.widget<Icon>(find.byIcon(Icons.info_outline));
      expect(icon.size, 16);
      expect(icon.color, colorScheme.tertiary);

      final text = tester.widget<Text>(find.text('reciprocal conversion'));
      expect(text.style?.fontSize, 14);
      expect(text.style?.color, colorScheme.tertiary);
    });

    testWidgets('puts a 4 dp gap between the icon and the text', (
      tester,
    ) async {
      await tester.pumpWidget(wrap(const ResultNotice('note')));
      final iconRight = tester.getTopRight(find.byIcon(Icons.info_outline)).dx;
      final textLeft = tester.getTopLeft(find.text('note')).dx;
      expect(textLeft - iconRight, 4);
    });

    testWidgets('long text wraps without overflowing', (tester) async {
      const longText =
          'rounded down to nearest 1|64 in, which is a very long note that '
          'cannot possibly fit on a single line of this narrow display';
      await tester.pumpWidget(wrap(const ResultNotice(longText), width: 200));
      expect(tester.takeException(), isNull);
      final textHeight = tester.getSize(find.text(longText)).height;
      expect(textHeight, greaterThan(14 * 2));
    });
  });
}
