import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:unitary/features/worksheet/presentation/worksheet_screen.dart';
import 'package:unitary/features/worksheet/state/worksheet_provider.dart';

import '../../../helpers/pump_app.dart';
import '../../../shared/rebuild_counter.dart';

// Pins the worksheet rebuild bound observed in the July 13, 2026 DevTools
// rebuild-tracking pass (see openspec/changes/performance-measurement/
// measurements.md): a single cell edit triggers at most one rebuild of the
// WorksheetScreen subtree, in which the other rows show recomputed values.
// The recompute path is synchronous — onRowChanged runs the engine in the
// same turn; there is no worksheet-side debounce (the ~150 µs engine pass
// makes that sound).

void main() {
  void selectTemplate(WidgetTester tester, String id) {
    final container = ProviderScope.containerOf(
      tester.element(find.byType(WorksheetScreen)),
    );
    container.read(worksheetProvider.notifier).selectWorksheet(id);
  }

  // The input field of the row labelled [label]: the text field nearest to
  // the label vertically.  Row indices are not field indices, because a unit
  // list row has a field per member.
  Finder fieldForLabel(WidgetTester tester, String label) {
    final labelY = tester.getCenter(find.text(label)).dy;
    final fields = find.byType(TextField);
    var nearest = 0;
    var nearestDistance = double.infinity;
    for (var i = 0; i < fields.evaluate().length; i++) {
      final distance = (tester.getCenter(fields.at(i)).dy - labelY).abs();
      if (distance < nearestDistance) {
        nearest = i;
        nearestDistance = distance;
      }
    }
    return fields.at(nearest);
  }

  testWidgets('a cell edit rebuilds the worksheet screen at most once '
      'and recomputes the other rows', (tester) async {
    await pumpApp(tester, WorksheetScreen(onNavigate: (_) {}));
    selectTemplate(tester, 'length');
    await tester.pumpAndSettle();

    // Focus the meter field first so focus changes are not part of the count.
    final meterField = fieldForLabel(tester, 'meter');
    await tester.tap(meterField);
    await tester.pumpAndSettle();

    final counter = RebuildCounter()..install(tester);
    addTearDown(() => counter.uninstall(tester));

    await tester.enterText(meterField, '2');
    await tester.pumpAndSettle();

    expect(
      counter.of('WorksheetScreen'),
      lessThanOrEqualTo(1),
      reason: 'one cell edit produces at most one screen rebuild',
    );

    // 2 meters = 200 centimeters: the recompute reached the other rows.
    final centimeterField = tester.widget<TextField>(
      fieldForLabel(tester, 'centimeter'),
    );
    expect(centimeterField.controller?.text, '200');
  });

  testWidgets('a second edit in the same cell also rebuilds at most once', (
    tester,
  ) async {
    await pumpApp(tester, WorksheetScreen(onNavigate: (_) {}));
    selectTemplate(tester, 'length');
    await tester.pumpAndSettle();

    final meterField = fieldForLabel(tester, 'meter');
    await tester.tap(meterField);
    await tester.pumpAndSettle();
    await tester.enterText(meterField, '2');
    await tester.pumpAndSettle();

    final counter = RebuildCounter()..install(tester);
    addTearDown(() => counter.uninstall(tester));

    // Steady-state keystroke: the source row is already active.
    await tester.enterText(meterField, '25');
    await tester.pumpAndSettle();

    expect(counter.of('WorksheetScreen'), lessThanOrEqualTo(1));

    final centimeterField = tester.widget<TextField>(
      fieldForLabel(tester, 'centimeter'),
    );
    expect(centimeterField.controller?.text, '2500');
  });
}
