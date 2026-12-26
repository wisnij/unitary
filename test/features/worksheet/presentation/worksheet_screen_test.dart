import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:unitary/features/worksheet/data/predefined_worksheets.dart';
import 'package:unitary/features/worksheet/presentation/widgets/unit_list_field.dart';
import 'package:unitary/features/worksheet/presentation/worksheet_screen.dart';
import 'package:unitary/features/worksheet/state/worksheet_provider.dart';
import 'package:unitary/shared/readable_width.dart';
import 'package:unitary/shared/utils/copy_to_clipboard.dart';

import '../../../helpers/pump_app.dart';
import '../../../helpers/repository_overrides.dart';

// Note: the test font gives every glyph a width of 1 em, so label widths are
// deterministic here but differ from device rendering.  The label column
// tests below rely only on relative widths.

void main() {
  late TestRepositories repos;

  setUp(() async {
    repos = await TestRepositories.create();
  });

  Future<void> pumpScreen(WidgetTester tester) =>
      pumpApp(tester, WorksheetScreen(onNavigate: (_) {}), repos: repos);

  // Selects a worksheet template by id via the provider, so tests can assume
  // an active worksheet (none is selected on launch).
  void selectTemplate(WidgetTester tester, String id) {
    final container = ProviderScope.containerOf(
      tester.element(find.byType(WorksheetScreen)),
    );
    container.read(worksheetProvider.notifier).selectWorksheet(id);
  }

  group('WorksheetScreen', () {
    testWidgets('no worksheet is selected on launch', (tester) async {
      await pumpScreen(tester);

      final container = ProviderScope.containerOf(
        tester.element(find.byType(WorksheetScreen)),
      );
      expect(container.read(worksheetProvider).worksheetId, isNull);
      // The placeholder is shown (default test window is the medium tier).
      expect(find.text('Select a worksheet'), findsOneWidget);
    });

    testWidgets('wraps worksheet content in the shared ReadableWidth cap', (
      tester,
    ) async {
      await pumpScreen(tester);
      selectTemplate(tester, 'length');
      await tester.pumpAndSettle();

      expect(find.byType(ReadableWidth), findsOneWidget);
    });

    testWidgets('shows rows for the selected template', (tester) async {
      await pumpScreen(tester);
      selectTemplate(tester, 'length');
      await tester.pumpAndSettle();

      final activeTemplate = predefinedWorksheets.firstWhere(
        (t) => t.id == 'length',
      );

      // All row labels for the active template should be visible.
      for (final row in activeTemplate.rows) {
        expect(
          find.text(row.label),
          findsAtLeastNWidgets(1),
          reason: '${row.label} label not found',
        );
      }
    });

    testWidgets('shows row expression as secondary label', (tester) async {
      await pumpScreen(tester);
      selectTemplate(tester, 'length');
      await tester.pumpAndSettle();

      final activeTemplate = predefinedWorksheets.firstWhere(
        (t) => t.id == 'length',
      );
      final firstExpression = activeTemplate.rows.first.expression;

      expect(find.text(firstExpression), findsAtLeastNWidgets(1));
    });

    testWidgets('dropdown lists templates in alphabetical order', (
      tester,
    ) async {
      // The AppBar dropdown is the compact-width selector; at medium/expanded
      // the templates are listed in a left pane instead (see
      // worksheet_two_pane_test.dart).
      tester.view.devicePixelRatio = 1.0;
      tester.view.physicalSize = const Size(590, 800);
      addTearDown(tester.view.reset);
      await pumpScreen(tester);
      // A worksheet must be active for the dropdown selector to appear.
      selectTemplate(tester, 'length');
      await tester.pumpAndSettle();

      await tester.tap(find.byType(DropdownButton<String>));
      await tester.pumpAndSettle();

      final expectedOrder = predefinedWorksheets.map((t) => t.name).toList()
        ..sort((a, b) => a.toLowerCase().compareTo(b.toLowerCase()));

      // Verify items appear in alphabetical top-to-bottom order.
      // Use skipOffstage: false so items scrolled off-screen are still found.
      double prevBottom = double.negativeInfinity;
      for (final name in expectedOrder) {
        final itemFinder = find.text(name, skipOffstage: false).last;
        final itemTop = tester.getTopLeft(itemFinder).dy;
        expect(
          itemTop,
          greaterThan(prevBottom),
          reason: '$name should appear below the previous item',
        );
        prevBottom = tester.getBottomLeft(itemFinder).dy;
      }
    });

    testWidgets('active row is not overwritten when engine updates', (
      tester,
    ) async {
      await pumpScreen(tester);
      selectTemplate(tester, 'length');
      await tester.pumpAndSettle();

      // Find the meters text field (first row of length worksheet).
      final textFields = find.byType(TextField);
      await tester.enterText(textFields.first, '1');
      // Wait for debounce.
      await tester.pump(const Duration(milliseconds: 600));
      await tester.pump();

      // The first field should still show '1' (the user's input).
      final firstController = tester
          .widget<TextField>(textFields.first)
          .controller!;
      expect(firstController.text, '1');
    });
  });

  group('WorksheetScreen source row indicator', () {
    // Makes the first row of the length worksheet the source row by typing
    // into it, then settles the debounced recompute.
    Future<void> pumpWithSourceRow(WidgetTester tester) async {
      await pumpScreen(tester);
      selectTemplate(tester, 'length');
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField).first, '1');
      await tester.pump(const Duration(milliseconds: 600));
      await tester.pump();
    }

    OutlineInputBorder? enabledBorderOf(WidgetTester tester, int index) {
      final field = tester.widget<TextField>(find.byType(TextField).at(index));
      return field.decoration?.enabledBorder as OutlineInputBorder?;
    }

    testWidgets('source row shows a 2 dp primary border, others default', (
      tester,
    ) async {
      await pumpWithSourceRow(tester);

      final context = tester.element(find.byType(TextField).first);
      final primary = Theme.of(context).colorScheme.primary;

      final sourceBorder = enabledBorderOf(tester, 0);
      expect(sourceBorder, isNotNull);
      expect(sourceBorder!.borderSide.color, primary);
      expect(sourceBorder.borderSide.width, 2);

      // Non-source rows keep the default enabled border.
      expect(enabledBorderOf(tester, 1), isNull);
      expect(enabledBorderOf(tester, 2), isNull);
    });

    testWidgets('source row keeps the supplementary tint', (tester) async {
      await pumpWithSourceRow(tester);

      final fields = tester
          .widgetList<TextField>(find.byType(TextField))
          .toList();
      expect(fields[0].decoration?.filled, isTrue);
      expect(fields[0].decoration?.fillColor, isNotNull);
      expect(fields[1].decoration?.filled, isNot(isTrue));
    });

    testWidgets('source row height matches non-source row height', (
      tester,
    ) async {
      await pumpWithSourceRow(tester);

      final sourceHeight = tester.getSize(find.byType(TextField).first).height;
      final normalHeight = tester.getSize(find.byType(TextField).at(1)).height;
      expect(sourceHeight, normalHeight);
    });

    testWidgets('focus without keystroke does not move the border', (
      tester,
    ) async {
      await pumpWithSourceRow(tester);

      // Tap another row without typing; source ownership must not transfer.
      await tester.tap(find.byType(TextField).at(2));
      await tester.pump(const Duration(milliseconds: 600));
      await tester.pump();

      expect(enabledBorderOf(tester, 0), isNotNull);
      expect(enabledBorderOf(tester, 2), isNull);
    });
  });

  group('WorksheetScreen error display', () {
    // Typing -1 into the Kelvin row (below absolute zero) makes the Celsius
    // and Fahrenheit function rows produce "out of bounds" errors, while the
    // Rankine unit row converts normally.
    Future<void> pumpTemperatureError(WidgetTester tester) async {
      await pumpScreen(tester);
      selectTemplate(tester, 'temperature');
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField).first, '-1');
      // Wait for debounce.
      await tester.pump(const Duration(milliseconds: 600));
      await tester.pump();
    }

    testWidgets('erroring cell shows the message in-field with error color', (
      tester,
    ) async {
      await pumpTemperatureError(tester);

      final fields = tester
          .widgetList<TextField>(find.byType(TextField))
          .toList();
      final celsius = fields[1];
      expect(celsius.controller!.text, 'out of bounds');
      final context = tester.element(find.byType(TextField).at(1));
      expect(celsius.style?.color, Theme.of(context).colorScheme.error);
    });

    testWidgets('erroring cell shows an error prefix icon', (tester) async {
      await pumpTemperatureError(tester);

      // With -1 K, four function rows error (Celsius, Fahrenheit, Réaumur,
      // gas mark); each shows the freeform-style error icon.
      expect(find.byIcon(Icons.error_outline), findsNWidgets(4));
    });

    testWidgets('error state is exposed to assistive technology', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      await pumpTemperatureError(tester);

      // Each error icon carries an "Error" semantic label, so a screen
      // reader conveys the error state alongside the message text.
      expect(find.bySemanticsLabel('Error'), findsNWidgets(4));

      handle.dispose();
    });

    testWidgets('erroring fields are marked invalid in semantics', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      await pumpTemperatureError(tester);

      // The four erroring fields carry validationResult: invalid on their
      // own text-field semantics node; the two valid fields do not.
      var invalidFields = 0;
      var otherFields = 0;
      void visit(SemanticsNode node) {
        final data = node.getSemanticsData();
        if (data.flagsCollection.isTextField) {
          if (data.validationResult == SemanticsValidationResult.invalid) {
            invalidFields++;
          } else {
            otherFields++;
          }
        }
        node.visitChildren((child) {
          visit(child);
          return true;
        });
      }

      var root = tester.getSemantics(find.byType(MaterialApp));
      while (root.parent != null) {
        root = root.parent!;
      }
      visit(root);
      expect(invalidFields, 4);
      expect(otherFields, 2);

      handle.dispose();
    });

    testWidgets('error field height matches normal field height', (
      tester,
    ) async {
      await pumpTemperatureError(tester);

      // The prefix icon must not change the field height (its default 48 dp
      // minimum constraints are overridden), so row spacing stays uniform.
      final errorHeight = tester.getSize(find.byType(TextField).at(1)).height;
      final normalHeight = tester.getSize(find.byType(TextField).at(3)).height;
      expect(errorHeight, normalHeight);
    });

    testWidgets('non-error cells are unaffected', (tester) async {
      await pumpTemperatureError(tester);

      final fields = tester
          .widgetList<TextField>(find.byType(TextField))
          .toList();
      // Kelvin row keeps the user's raw text.
      expect(fields[0].controller!.text, '-1');
      expect(fields[0].style, isNull);
      expect(fields[0].decoration?.prefixIcon, isNull);
      // Rankine row shows a normal converted value with no error styling.
      expect(fields[3].controller!.text, isNotEmpty);
      expect(fields[3].style, isNull);
      expect(fields[3].decoration?.prefixIcon, isNull);
    });

    testWidgets('valid input shows no error icon anywhere', (tester) async {
      await pumpScreen(tester);
      selectTemplate(tester, 'temperature');
      await tester.pumpAndSettle();
      // 450 K is within every row's domain, including gas mark (oven range).
      await tester.enterText(find.byType(TextField).first, '450');
      await tester.pump(const Duration(milliseconds: 600));
      await tester.pump();

      expect(find.byIcon(Icons.error_outline), findsNothing);
      final fields = tester
          .widgetList<TextField>(find.byType(TextField))
          .toList();
      for (final field in fields) {
        expect(field.style, isNull);
      }
    });
  });

  group('WorksheetScreen semantics geometry', () {
    testWidgets('field semantics rects align with their render rects', (
      tester,
    ) async {
      // Regression test for a RenderTable semantics bug: without an explicit
      // cell role on each cell (provided by TableCell), the table adds a
      // cell-offset transform on top of the child's own offset, shifting the
      // assistive-technology focus rectangle sideways off the real field.
      final handle = tester.ensureSemantics();
      await pumpScreen(tester);
      selectTemplate(tester, 'temperature');
      await tester.pumpAndSettle();

      // Collect the text-field semantics nodes in traversal order.
      final nodes = <SemanticsNode>[];
      void visit(SemanticsNode node) {
        if (node.getSemanticsData().flagsCollection.isTextField) {
          nodes.add(node);
        }
        node.visitChildren((child) {
          visit(child);
          return true;
        });
      }

      var root = tester.getSemantics(find.byType(MaterialApp));
      while (root.parent != null) {
        root = root.parent!;
      }
      visit(root);

      final fieldCount = tester
          .widgetList<TextField>(find.byType(TextField))
          .length;
      expect(nodes.length, fieldCount);

      // The root semantics transform is scaled by the device pixel ratio.
      final dpr = tester.view.devicePixelRatio;
      for (var i = 0; i < nodes.length; i++) {
        var transform = Matrix4.identity();
        SemanticsNode? n = nodes[i];
        while (n != null) {
          if (n.transform != null) {
            transform = (n.transform!.clone())..multiply(transform);
          }
          n = n.parent;
        }
        final semanticsRect = MatrixUtils.transformRect(
          transform,
          nodes[i].rect,
        );
        final renderRect = tester.getRect(find.byType(TextField).at(i));
        expect(
          semanticsRect.left,
          closeTo(renderRect.left * dpr, 0.1),
          reason: 'field $i semantics rect misaligned horizontally',
        );
        expect(
          semanticsRect.top,
          closeTo(renderRect.top * dpr, 0.1),
          reason: 'field $i semantics rect misaligned vertically',
        );
      }

      handle.dispose();
    });
  });

  group('WorksheetScreen copy semantics', () {
    List<MethodCall> clipboardCalls = [];

    setUp(() {
      clipboardCalls = [];
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(SystemChannels.platform, (call) async {
            if (call.method == 'Clipboard.setData') {
              clipboardCalls.add(call);
            }
            return null;
          });
    });

    tearDown(() {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(SystemChannels.platform, null);
    });

    String? lastClipboardText() {
      if (clipboardCalls.isEmpty) {
        return null;
      }
      final args = clipboardCalls.last.arguments as Map;
      return args['text'] as String?;
    }

    // Returns the first semantics node exposing a custom action with [label].
    SemanticsNode? findCustomActionNode(WidgetTester tester, String label) {
      SemanticsNode? result;
      bool visit(SemanticsNode node) {
        if (result != null) {
          return false;
        }
        final ids = node.getSemanticsData().customSemanticsActionIds;
        if (ids != null) {
          for (final id in ids) {
            if (CustomSemanticsAction.getAction(id)?.label == label) {
              result = node;
              return false;
            }
          }
        }
        node.visitChildren(visit);
        return true;
      }

      var root = tester.getSemantics(find.byType(MaterialApp));
      while (root.parent != null) {
        root = root.parent!;
      }
      visit(root);
      return result;
    }

    testWidgets('value field exposes a Copy value custom action', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      await pumpScreen(tester);
      selectTemplate(tester, 'length');
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField).first, '1');
      await tester.pump(const Duration(milliseconds: 600));
      await tester.pump();

      final node = findCustomActionNode(tester, 'Copy value');
      expect(node, isNotNull);

      // Invoking the custom action copies the field's current text.
      final actionId = CustomSemanticsAction.getIdentifier(
        const CustomSemanticsAction(label: 'Copy value'),
      );
      node!.owner!.performAction(
        node.id,
        SemanticsAction.customAction,
        actionId,
      );
      await tester.pump();

      expect(lastClipboardText(), '1');

      handle.dispose();
    });

    testWidgets('a long press on a value field copies it', (tester) async {
      await pumpScreen(tester);
      selectTemplate(tester, 'length');
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField).first, '1000');
      await tester.pump();
      FocusManager.instance.primaryFocus?.unfocus();
      await tester.pumpAndSettle();

      // The millimeter row shows 1.
      final field = find.byType(TextField).at(1);
      await tester.longPress(field);
      await tester.pump();

      expect(lastClipboardText(), '1');
      expect(find.text('Copied: 1'), findsOneWidget);
      final editable = tester.widget<EditableText>(
        find.descendant(of: field, matching: find.byType(EditableText)),
      );
      expect(editable.focusNode.hasFocus, isFalse);
      expect(editable.controller.selection.isCollapsed, isTrue);
    });

    testWidgets('a copy shows no snackbar when the system confirms it', (
      tester,
    ) async {
      await pumpApp(
        tester,
        WorksheetScreen(onNavigate: (_) {}),
        repos: repos,
        overrides: [systemConfirmsCopyProvider.overrideWithValue(true)],
      );
      selectTemplate(tester, 'length');
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField).first, '1000');
      await tester.pump();
      FocusManager.instance.primaryFocus?.unfocus();
      await tester.pumpAndSettle();

      await tester.longPress(find.byType(TextField).at(1));
      await tester.pump();

      expect(lastClipboardText(), '1');
      expect(find.byType(SnackBar), findsNothing);
    });

    testWidgets('a long press on the focused field selects text', (
      tester,
    ) async {
      await pumpScreen(tester);
      selectTemplate(tester, 'length');
      await tester.pumpAndSettle();
      final field = find.byType(TextField).first;
      await tester.enterText(field, '1000');
      await tester.pumpAndSettle();

      await tester.longPress(field);
      await tester.pumpAndSettle();

      expect(lastClipboardText(), isNull);
      final editable = tester.widget<EditableText>(
        find.descendant(of: field, matching: find.byType(EditableText)),
      );
      expect(editable.focusNode.hasFocus, isTrue);
      expect(editable.controller.selection.isCollapsed, isFalse);
    });

    testWidgets('a long press on a unit list row copies it as a sum', (
      tester,
    ) async {
      await pumpScreen(tester);
      selectTemplate(tester, 'length');
      await tester.pumpAndSettle();
      ProviderScope.containerOf(
        tester.element(find.byType(WorksheetScreen)),
      ).read(worksheetProvider.notifier).onRowChanged('length', 3, '63');
      await tester.pump();

      await tester.longPress(
        find
            .descendant(
              of: find.byType(UnitListField),
              matching: find.byType(TextField),
            )
            .first,
      );
      await tester.pump();

      expect(lastClipboardText(), '5 ft + 3 in');
      expect(find.text('Copied: 5 ft + 3 in'), findsOneWidget);
    });

    testWidgets('Copy value action on an empty field is a no-op', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      await pumpScreen(tester);
      selectTemplate(tester, 'length');
      await tester.pumpAndSettle();

      final node = findCustomActionNode(tester, 'Copy value');
      expect(node, isNotNull);

      final actionId = CustomSemanticsAction.getIdentifier(
        const CustomSemanticsAction(label: 'Copy value'),
      );
      node!.owner!.performAction(
        node.id,
        SemanticsAction.customAction,
        actionId,
      );
      await tester.pump();

      expect(lastClipboardText(), isNull);

      handle.dispose();
    });
  });

  group('WorksheetScreen alignment', () {
    testWidgets('numeric values are right-aligned', (tester) async {
      await pumpScreen(tester);
      selectTemplate(tester, 'length');
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField).first, '1');
      await tester.pump();

      final fields = tester.widgetList<TextField>(find.byType(TextField));
      for (final field in fields.take(5)) {
        expect(field.textAlign, TextAlign.right);
      }
    });

    testWidgets('error text is left-aligned', (tester) async {
      await pumpScreen(tester);
      selectTemplate(tester, 'temperature');
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField).first, '-1');
      await tester.pump();

      final fields = tester
          .widgetList<TextField>(find.byType(TextField))
          .toList();
      expect(fields[0].textAlign, TextAlign.right); // Kelvin, valid
      expect(fields[1].textAlign, TextAlign.left); // Celsius, error
    });
  });

  group('WorksheetScreen label column', () {
    double labelColumnWidth(WidgetTester tester) =>
        tester.getTopRight(find.byType(Table)).dx -
        tester.getTopRight(find.byType(TextField).first).dx -
        8; // spacer column

    testWidgets('labels sit to the right of their fields', (tester) async {
      await pumpScreen(tester);
      selectTemplate(tester, 'length');
      await tester.pumpAndSettle();

      // The fields come first, so each number sits right next to the label
      // that names it.
      final fieldRect = tester.getRect(find.byType(TextField).at(1));
      final labelRect = tester.getRect(find.text('millimeter')); // row 1
      expect(labelRect.left, greaterThanOrEqualTo(fieldRect.right));
      expect(labelRect.center.dy, closeTo(fieldRect.center.dy, 12));
    });

    testWidgets('a screen reader reads each label before its field', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      await pumpScreen(tester);
      selectTemplate(tester, 'length');
      await tester.pumpAndSettle();

      // The field has no label of its own: the label read just before it
      // names it.  The label must still come first even though it is drawn
      // after the field.
      final order = tester.semantics.simulatedAccessibilityTraversal().toList();
      int indexOf(bool Function(SemanticsNode) test) => order.indexWhere(test);
      final millimeter = indexOf((n) => n.label.contains('millimeter'));
      final centimeter = indexOf((n) => n.label.contains('centimeter'));
      final fields = [
        for (var i = 0; i < order.length; i++)
          if (order[i].flagsCollection.isTextField) i,
      ];
      expect(millimeter, isNonNegative);
      expect(fields[1], greaterThan(millimeter));
      expect(fields[1], lessThan(centimeter));

      handle.dispose();
    });

    testWidgets('a screen reader reads the label without its expression', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      await pumpScreen(tester);
      selectTemplate(tester, 'length');
      await tester.pumpAndSettle();

      // The expression still shows on screen.
      expect(find.text('ft;in'), findsOneWidget);
      final labels = [
        for (final node in tester.semantics.simulatedAccessibilityTraversal())
          node.label,
      ];
      expect(labels, contains('foot-inch'));
      expect(labels, contains('foot'));
      expect(labels.where((l) => l.contains('ft;in')), isEmpty);
      expect(labels.where((l) => l.contains('mm')), isEmpty);

      handle.dispose();
    });

    testWidgets('labels are left-aligned within their column', (
      tester,
    ) async {
      await pumpScreen(tester);
      selectTemplate(tester, 'length');
      await tester.pumpAndSettle();

      final names = tester.getTopLeft(find.text('millimeter')).dx;
      final expressions = tester.getTopLeft(find.text('mm')).dx;
      final otherNames = tester.getTopLeft(find.text('foot-inch')).dx;
      expect(expressions, closeTo(names, 0.5));
      expect(otherNames, closeTo(names, 0.5));
    });

    testWidgets('a short-label template has a column narrower than 130 dp', (
      tester,
    ) async {
      await pumpScreen(tester);
      selectTemplate(tester, 'digital-storage');
      await tester.pumpAndSettle();

      // The widest label is 8 glyphs at 14 dp in the test font.
      expect(labelColumnWidth(tester), lessThan(130));
    });

    testWidgets('a long-label template is capped at the maximum', (
      tester,
    ) async {
      await pumpScreen(tester);
      selectTemplate(tester, 'currency');
      await tester.pumpAndSettle();

      // "United States dollar" would need 280 dp; the cap is 200 dp.
      expect(labelColumnWidth(tester), closeTo(200, 0.5));
    });

    testWidgets('all plain fields are equally wide', (tester) async {
      await pumpScreen(tester);
      selectTemplate(tester, 'digital-storage');
      await tester.pumpAndSettle();

      final widths = {
        for (final element in find.byType(TextField).evaluate())
          tester.getSize(find.byWidget(element.widget)).width,
      };
      expect(widths, hasLength(1));
    });
  });

  group('WorksheetScreen label long press', () {
    // Length rows: 3 = in, 4 = ft, 5 = ft;in.
    ProviderContainer containerOf(WidgetTester tester) =>
        ProviderScope.containerOf(tester.element(find.byType(WorksheetScreen)));

    List<String> lengthTexts(WidgetTester tester) {
      final template = predefinedWorksheets.firstWhere((t) => t.id == 'length');
      return [
        for (final v in containerOf(
          tester,
        ).read(worksheetProvider).valuesFor('length', template.rows.length))
          v.text,
      ];
    }

    testWidgets('transfers between plain rows', (tester) async {
      await pumpScreen(tester);
      selectTemplate(tester, 'length');
      await tester.pumpAndSettle();
      containerOf(
        tester,
      ).read(worksheetProvider.notifier).onRowChanged('length', 4, '1');
      await tester.pump();

      await tester.longPress(find.text('inch'));
      await tester.pump();

      expect(lengthTexts(tester)[3], '1');
      expect(containerOf(tester).read(worksheetProvider).activeRowIndex, 3);
    });

    testWidgets('is a no-op when no row is active', (tester) async {
      await pumpScreen(tester);
      selectTemplate(tester, 'length');
      await tester.pumpAndSettle();
      final notifier = containerOf(tester).read(worksheetProvider.notifier);
      notifier.onRowChanged('length', 4, '1');
      // Switching worksheets clears the active row but keeps the values, so
      // the rows have text that a transfer would change.
      notifier.selectWorksheet('mass');
      notifier.selectWorksheet('length');
      await tester.pumpAndSettle();
      expect(
        containerOf(tester).read(worksheetProvider).activeRowIndex,
        isNull,
      );
      final before = lengthTexts(tester);
      expect(before[3], isNotEmpty);

      await tester.longPress(find.text('inch'));
      await tester.pump();

      expect(lengthTexts(tester), before);
      expect(
        containerOf(tester).read(worksheetProvider).activeRowIndex,
        isNull,
      );
    });

    testWidgets('responds anywhere in the row\'s label cell', (tester) async {
      await pumpScreen(tester);
      selectTemplate(tester, 'length');
      await tester.pumpAndSettle();
      containerOf(
        tester,
      ).read(worksheetProvider.notifier).onRowChanged('length', 4, '1');
      await tester.pump();

      // "inch" is short, so the far right of the label column is beyond its
      // text, and the field's top edge is above it.
      final field = tester.getRect(find.byType(TextField).at(3));
      final label = tester.getRect(find.text('inch'));
      final columnRight = tester.getTopRight(find.byType(Table)).dx;
      final point = Offset(columnRight - 2, field.top + 2);
      expect(point.dx, greaterThan(label.right));
      expect(point.dy, lessThan(label.top));

      await tester.longPressAt(point);
      await tester.pump();

      expect(lengthTexts(tester)[3], '1');
      expect(containerOf(tester).read(worksheetProvider).activeRowIndex, 3);
    });

    testWidgets('a label taller than its field still fits its cell', (
      tester,
    ) async {
      // At a large text size the two-line label is taller than the one-line
      // field, so the label decides the row's height.
      tester.platformDispatcher.textScaleFactorTestValue = 2.0;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await pumpScreen(tester);
      selectTemplate(tester, 'length');
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      final field = tester.getRect(find.byType(TextField).at(3));
      final name = tester.getRect(find.text('inch'));
      final expression = tester.getRect(find.text('in'));
      expect(expression.bottom - name.top, greaterThan(field.height));
    });

    testWidgets('is a no-op on a unit list row', (tester) async {
      await pumpScreen(tester);
      selectTemplate(tester, 'length');
      await tester.pumpAndSettle();
      containerOf(
        tester,
      ).read(worksheetProvider.notifier).onRowChanged('length', 4, '1');
      await tester.pump();

      await tester.longPress(find.text('foot-inch'));
      await tester.pump();

      expect(lengthTexts(tester)[5], '1;0');
      expect(containerOf(tester).read(worksheetProvider).activeRowIndex, 4);
    });

    testWidgets('is a no-op from a unit list source', (tester) async {
      await pumpScreen(tester);
      selectTemplate(tester, 'length');
      await tester.pumpAndSettle();
      containerOf(
        tester,
      ).read(worksheetProvider.notifier).onRowChanged('length', 5, '5;3');
      await tester.pump();

      await tester.longPress(find.text('inch'));
      await tester.pump();

      expect(lengthTexts(tester)[3], '63');
      expect(containerOf(tester).read(worksheetProvider).activeRowIndex, 5);
    });
  });

  group('WorksheetScreen unit list rows', () {
    ProviderContainer containerOf(WidgetTester tester) =>
        ProviderScope.containerOf(tester.element(find.byType(WorksheetScreen)));

    Finder listSegments() => find.descendant(
      of: find.byType(UnitListField),
      matching: find.byType(TextField),
    );

    testWidgets('unit list segments are labelled with unit main names', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      await pumpScreen(tester);
      selectTemplate(tester, 'length');
      await tester.pumpAndSettle();

      expect(find.bySemanticsLabel('foot-inch, foot'), findsOneWidget);
      expect(find.bySemanticsLabel('foot-inch, inch'), findsOneWidget);
      handle.dispose();
    });

    testWidgets('a unit list row shows a segment per member', (tester) async {
      await pumpScreen(tester);
      selectTemplate(tester, 'mass');
      await tester.pumpAndSettle();

      expect(find.byType(UnitListField), findsOneWidget);
      expect(listSegments(), findsNWidgets(2));
      for (final unit in [' lb', ' oz']) {
        expect(
          find.descendant(
            of: find.byType(UnitListField),
            matching: find.text(unit),
          ),
          findsOneWidget,
        );
      }
    });

    testWidgets('a unit list row is as tall as a plain row', (tester) async {
      await pumpScreen(tester);
      selectTemplate(tester, 'mass');
      await tester.pumpAndSettle();

      final listHeight = tester.getSize(find.byType(UnitListField)).height;
      final plainHeight = tester.getSize(find.byType(TextField).first).height;
      expect(listHeight, plainHeight);
    });

    testWidgets('a target unit list row shows the breakdown', (tester) async {
      await pumpScreen(tester);
      selectTemplate(tester, 'length');
      await tester.pumpAndSettle();
      containerOf(
        tester,
      ).read(worksheetProvider.notifier).onRowChanged('length', 7, '1');
      await tester.pump();

      final texts = [
        for (final field in tester.widgetList<TextField>(listSegments()))
          field.controller!.text,
      ];
      expect(texts, ['3', '3.3700787']);
    });

    testWidgets('typing in a segment makes the row the source', (
      tester,
    ) async {
      await pumpScreen(tester);
      selectTemplate(tester, 'length');
      await tester.pumpAndSettle();
      await tester.enterText(listSegments().first, '5');
      await tester.pump();
      await tester.enterText(listSegments().last, '3');
      await tester.pump();

      final state = containerOf(tester).read(worksheetProvider);
      expect(state.activeRowIndex, 5);
      final values = state.valuesFor('length', 11);
      expect(values[5].text, '5;3');
      expect(values[3].text, '63');
    });

    testWidgets('the source unit list row has the source border', (
      tester,
    ) async {
      await pumpScreen(tester);
      selectTemplate(tester, 'length');
      await tester.pumpAndSettle();
      await tester.enterText(listSegments().first, '5');
      await tester.pump();

      final decorator = tester.widget<InputDecorator>(
        find
            .descendant(
              of: find.byType(UnitListField),
              matching: find.byType(InputDecorator),
            )
            .first,
      );
      final border = decorator.decoration.enabledBorder as OutlineInputBorder?;
      final context = tester.element(find.byType(UnitListField));
      expect(border?.borderSide.color, Theme.of(context).colorScheme.primary);
      expect(border?.borderSide.width, 2);
    });
  });
}
