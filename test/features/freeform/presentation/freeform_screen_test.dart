import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:unitary/core/domain/models/dimension.dart';
import 'package:unitary/core/domain/models/quantity.dart';
import 'package:unitary/features/freeform/data/idle_examples.dart';
import 'package:unitary/features/freeform/presentation/freeform_screen.dart';
import 'package:unitary/features/freeform/presentation/widgets/completion_area.dart';
import 'package:unitary/features/freeform/presentation/widgets/result_display.dart';
import 'package:unitary/features/freeform/state/freeform_provider.dart';
import 'package:unitary/features/freeform/state/freeform_state.dart';
import 'package:unitary/features/settings/models/user_settings.dart';
import 'package:unitary/shared/readable_width.dart';

import '../../../helpers/pump_app.dart';
import '../../../helpers/repository_overrides.dart';

void main() {
  late TestRepositories repos;

  setUp(() async {
    repos = await TestRepositories.create();
  });

  Widget buildApp({
    EvaluationMode evaluationMode = EvaluationMode.realtime,
    EvaluationResult? freeformState,
  }) {
    return ProviderScope(
      overrides: [
        ...repos.overrides,
        if (freeformState != null)
          freeformProvider.overrideWith(
            () => _StubFreeformNotifier(freeformState),
          ),
      ],
      child: MaterialApp(
        home: FreeformScreen(onNavigate: (_) {}),
      ),
    );
  }

  group('FreeformScreen', () {
    testWidgets('wraps content in the shared ReadableWidth cap', (
      tester,
    ) async {
      await tester.pumpWidget(buildApp());
      expect(find.byType(ReadableWidth), findsOneWidget);
    });

    testWidgets('renders input and output fields', (tester) async {
      await tester.pumpWidget(buildApp());
      expect(find.widgetWithText(TextField, 'Convert from'), findsOneWidget);
      expect(
        find.widgetWithText(TextField, 'Convert to (optional)'),
        findsOneWidget,
      );
    });

    testWidgets('shows idle placeholder initially', (tester) async {
      await tester.pumpWidget(buildApp());
      expect(find.text('Enter an expression above.'), findsOneWidget);
    });

    testWidgets('typing in real-time mode triggers debounced evaluation', (
      tester,
    ) async {
      await tester.pumpWidget(buildApp());

      await tester.enterText(
        find.widgetWithText(TextField, 'Convert from'),
        '5',
      );
      await tester.pump();
      // Before debounce fires, should still show idle.
      expect(find.text('Enter an expression above.'), findsOneWidget);

      // Wait for debounce (500ms + buffer).
      await tester.pump(const Duration(milliseconds: 600));
      expect(find.text('5'), findsWidgets); // Input field + result.
    });

    testWidgets('Enter key triggers immediate evaluation', (tester) async {
      await tester.pumpWidget(buildApp());

      await tester.enterText(
        find.widgetWithText(TextField, 'Convert from'),
        '2 + 3',
      );
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pump();
      expect(find.text('5'), findsWidgets);
    });

    testWidgets('clear button clears input and result', (tester) async {
      await tester.pumpWidget(buildApp());

      await tester.enterText(
        find.widgetWithText(TextField, 'Convert from'),
        '5',
      );
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pump();

      // Find and tap clear button.
      final clearButton = find.byIcon(Icons.clear);
      expect(clearButton, findsOneWidget);
      await tester.tap(clearButton);
      await tester.pump();

      expect(find.text('Enter an expression above.'), findsOneWidget);
    });

    testWidgets('conversion between two fields works', (tester) async {
      await tester.pumpWidget(buildApp());

      await tester.enterText(
        find.widgetWithText(TextField, 'Convert from'),
        '5 miles',
      );
      await tester.enterText(
        find.widgetWithText(TextField, 'Convert to (optional)'),
        'km',
      );
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pump();

      // Just verify we don't see the idle text — conversion happened.
      expect(find.text('Enter an expression above.'), findsNothing);
    });

    testWidgets('on-submit mode shows evaluate button', (tester) async {
      await pumpApp(
        tester,
        FreeformScreen(onNavigate: (_) {}),
        repos: await TestRepositories.create(
          initialPrefs: {'evaluationMode': 'onSubmit'},
        ),
      );

      expect(find.widgetWithText(ElevatedButton, 'Evaluate'), findsOneWidget);
    });

    testWidgets('on-submit mode does not evaluate on typing', (tester) async {
      await pumpApp(
        tester,
        FreeformScreen(onNavigate: (_) {}),
        repos: await TestRepositories.create(
          initialPrefs: {'evaluationMode': 'onSubmit'},
        ),
      );

      await tester.enterText(
        find.widgetWithText(TextField, 'Convert from'),
        '5',
      );
      await tester.pump(const Duration(milliseconds: 600));

      // Should still show idle — no auto-evaluation.
      expect(find.text('Enter an expression above.'), findsOneWidget);
    });

    testWidgets('evaluate button triggers evaluation in on-submit mode', (
      tester,
    ) async {
      await pumpApp(
        tester,
        FreeformScreen(onNavigate: (_) {}),
        repos: await TestRepositories.create(
          initialPrefs: {'evaluationMode': 'onSubmit'},
        ),
      );

      await tester.enterText(
        find.widgetWithText(TextField, 'Convert from'),
        '2 + 3',
      );
      await tester.pump();

      await tester.tap(find.widgetWithText(ElevatedButton, 'Evaluate'));
      await tester.pump();

      expect(find.text('5'), findsWidgets);
    });

    testWidgets('real-time mode does not show evaluate button', (tester) async {
      await tester.pumpWidget(buildApp());
      expect(find.widgetWithText(ElevatedButton, 'Evaluate'), findsNothing);
    });

    testWidgets('parse error shows error message', (tester) async {
      await tester.pumpWidget(buildApp());

      await tester.enterText(
        find.widgetWithText(TextField, 'Convert from'),
        '5 +',
      );
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pump();

      expect(find.byIcon(Icons.error_outline), findsOneWidget);
    });
  });

  group('FreeformScreen — Enter navigation', () {
    bool fieldHasFocus(WidgetTester tester, String label) {
      final field = tester.widget<TextField>(
        find.widgetWithText(TextField, label),
      );
      return field.focusNode?.hasFocus ?? false;
    }

    testWidgets(
      'Enter in Convert-from moves focus to Convert-to',
      (tester) async {
        await tester.pumpWidget(buildApp());

        await tester.tap(find.widgetWithText(TextField, 'Convert from'));
        await tester.pump();
        await tester.enterText(
          find.widgetWithText(TextField, 'Convert from'),
          '5 m',
        );
        await tester.pump();

        await tester.testTextInput.receiveAction(TextInputAction.next);
        await tester.pump();

        expect(fieldHasFocus(tester, 'Convert from'), isFalse);
        expect(fieldHasFocus(tester, 'Convert to (optional)'), isTrue);
      },
    );

    testWidgets(
      'Enter in Convert-from still evaluates in on-submit mode',
      (tester) async {
        await pumpApp(
          tester,
          FreeformScreen(onNavigate: (_) {}),
          repos: await TestRepositories.create(
            initialPrefs: {'evaluationMode': 'onSubmit'},
          ),
        );

        await tester.enterText(
          find.widgetWithText(TextField, 'Convert from'),
          '2 + 3',
        );
        await tester.pump();

        await tester.testTextInput.receiveAction(TextInputAction.next);
        await tester.pump();

        expect(find.text('5'), findsWidgets);
      },
    );

    testWidgets(
      'Enter in Convert-to dismisses focus from both fields and evaluates',
      (tester) async {
        await tester.pumpWidget(buildApp());

        await tester.enterText(
          find.widgetWithText(TextField, 'Convert from'),
          '5 miles',
        );
        await tester.tap(
          find.widgetWithText(TextField, 'Convert to (optional)'),
        );
        await tester.pump();
        await tester.enterText(
          find.widgetWithText(TextField, 'Convert to (optional)'),
          'km',
        );
        await tester.pump();

        await tester.testTextInput.receiveAction(TextInputAction.done);
        await tester.pump();

        expect(fieldHasFocus(tester, 'Convert from'), isFalse);
        expect(fieldHasFocus(tester, 'Convert to (optional)'), isFalse);
        // Evaluation occurred — no longer showing the idle placeholder.
        expect(find.text('Enter an expression above.'), findsNothing);
      },
    );

    testWidgets(
      'Enter on a wrapped Convert-from field submits without inserting a newline',
      (tester) async {
        await tester.pumpWidget(buildApp());

        final fromFinder = find.widgetWithText(TextField, 'Convert from');
        final singleLineHeight = tester
            .getSize(find.widgetWithText(TextField, 'Convert to (optional)'))
            .height;

        // Long enough to wrap within the ReadableWidth-capped field.
        final longExpression = '${'1 + ' * 30}1'; // evaluates to 31
        await tester.tap(fromFinder);
        await tester.pump();
        await tester.enterText(fromFinder, longExpression);
        await tester.pump();

        // The field has wrapped: taller than the single-line output field.
        expect(
          tester.getSize(fromFinder).height,
          greaterThan(singleLineHeight),
        );

        await tester.testTextInput.receiveAction(TextInputAction.next);
        await tester.pump();

        // Submit semantics preserved: evaluated, focus advanced, no newline.
        expect(find.text('31'), findsWidgets);
        expect(fieldHasFocus(tester, 'Convert from'), isFalse);
        expect(fieldHasFocus(tester, 'Convert to (optional)'), isTrue);
        final fromField = tester.widget<TextField>(fromFinder);
        expect(fromField.controller?.text, isNot(contains('\n')));
      },
    );

    testWidgets(
      'Enter on a wrapped Convert-to field submits without inserting a newline',
      (tester) async {
        await tester.pumpWidget(buildApp());

        final toFinder = find.widgetWithText(
          TextField,
          'Convert to (optional)',
        );

        await tester.enterText(
          find.widgetWithText(TextField, 'Convert from'),
          '5 miles',
        );
        await tester.tap(toFinder);
        await tester.pump();
        final singleLineHeight = tester
            .getSize(find.widgetWithText(TextField, 'Convert from'))
            .height;
        // A conformable sum of lengths, long enough to wrap.
        final longTarget = '${'km + ' * 25}km';
        await tester.enterText(toFinder, longTarget);
        await tester.pump();

        expect(tester.getSize(toFinder).height, greaterThan(singleLineHeight));

        await tester.testTextInput.receiveAction(TextInputAction.done);
        await tester.pump();

        // Submit semantics preserved: evaluated, focus dismissed, no newline.
        expect(find.text('Enter an expression above.'), findsNothing);
        expect(fieldHasFocus(tester, 'Convert to (optional)'), isFalse);
        final toField = tester.widget<TextField>(toFinder);
        expect(toField.controller?.text, isNot(contains('\n')));
      },
    );
  });

  group('FreeformScreen — swap button', () {
    testWidgets('swap button is in the app bar, before the other actions', (
      tester,
    ) async {
      // Compact width, where the history button is also an app bar action.
      tester.view.devicePixelRatio = 1.0;
      tester.view.physicalSize = const Size(400, 800);
      addTearDown(tester.view.reset);

      await tester.pumpWidget(buildApp());

      Finder inAppBar(IconData icon) => find.descendant(
        of: find.byType(AppBar),
        matching: find.byIcon(icon),
      );

      expect(find.byIcon(Icons.swap_vert), findsOneWidget);
      expect(inAppBar(Icons.swap_vert), findsOneWidget);
      final swap = tester.getCenter(inAppBar(Icons.swap_vert)).dx;
      final history = tester.getCenter(inAppBar(Icons.history)).dx;
      final conformable = tester.getCenter(inAppBar(Icons.balance)).dx;
      expect(swap, lessThan(history));
      expect(history, lessThan(conformable));
    });

    testWidgets('swap button has a tooltip', (tester) async {
      await tester.pumpWidget(buildApp());
      final button = tester.widget<IconButton>(
        find.widgetWithIcon(IconButton, Icons.swap_vert),
      );
      expect(button.tooltip, 'Swap from and to');
    });

    testWidgets('the two fields are separated by a 16 dp gap', (tester) async {
      await tester.pumpWidget(buildApp());
      final from = tester.getRect(
        find.widgetWithText(TextField, 'Convert from'),
      );
      final to = tester.getRect(
        find.widgetWithText(TextField, 'Convert to (optional)'),
      );
      expect(to.top - from.bottom, 16);
    });

    testWidgets('swap button stays in the app bar at two-pane width', (
      tester,
    ) async {
      tester.view.devicePixelRatio = 1.0;
      tester.view.physicalSize = const Size(1200, 800);
      addTearDown(tester.view.reset);

      await tester.pumpWidget(buildApp());
      expect(
        find.descendant(
          of: find.byType(AppBar),
          matching: find.byIcon(Icons.swap_vert),
        ),
        findsOneWidget,
      );
    });

    Finder findSwapButton() => find.ancestor(
      of: find.byIcon(Icons.swap_vert),
      matching: find.byType(IconButton),
    );

    testWidgets('swap button is disabled when both fields are empty', (
      tester,
    ) async {
      await tester.pumpWidget(buildApp());
      final btn = tester.widget<IconButton>(findSwapButton());
      expect(btn.onPressed, isNull);
    });

    testWidgets('swap button is disabled when only input field has text', (
      tester,
    ) async {
      await tester.pumpWidget(buildApp());
      await tester.enterText(
        find.widgetWithText(TextField, 'Convert from'),
        '5 miles',
      );
      await tester.pump();
      final btn = tester.widget<IconButton>(findSwapButton());
      expect(btn.onPressed, isNull);
    });

    testWidgets('swap button is disabled when only output field has text', (
      tester,
    ) async {
      await tester.pumpWidget(buildApp());
      await tester.enterText(
        find.widgetWithText(TextField, 'Convert to (optional)'),
        'km',
      );
      await tester.pump();
      final btn = tester.widget<IconButton>(findSwapButton());
      expect(btn.onPressed, isNull);
    });

    testWidgets('swap button is enabled when both fields have text', (
      tester,
    ) async {
      await tester.pumpWidget(buildApp());
      await tester.enterText(
        find.widgetWithText(TextField, 'Convert from'),
        '5 miles',
      );
      await tester.enterText(
        find.widgetWithText(TextField, 'Convert to (optional)'),
        'km',
      );
      await tester.pump();
      final btn = tester.widget<IconButton>(findSwapButton());
      expect(btn.onPressed, isNotNull);
    });

    testWidgets('tapping swap exchanges field contents', (tester) async {
      await tester.pumpWidget(buildApp());

      await tester.enterText(
        find.widgetWithText(TextField, 'Convert from'),
        '5 miles',
      );
      await tester.enterText(
        find.widgetWithText(TextField, 'Convert to (optional)'),
        'km',
      );
      await tester.pump();

      await tester.tap(find.byIcon(Icons.swap_vert));
      await tester.pump();

      final inputField = tester.widget<TextField>(
        find.widgetWithText(TextField, 'km'),
      );
      final outputField = tester.widget<TextField>(
        find.widgetWithText(TextField, '5 miles'),
      );
      expect(inputField.controller?.text, 'km');
      expect(outputField.controller?.text, '5 miles');
    });

    testWidgets('tapping swap triggers immediate evaluation', (tester) async {
      await tester.pumpWidget(buildApp());

      await tester.enterText(
        find.widgetWithText(TextField, 'Convert from'),
        '5 miles',
      );
      await tester.enterText(
        find.widgetWithText(TextField, 'Convert to (optional)'),
        'km',
      );
      await tester.pump();

      // Tap swap without waiting for debounce.
      await tester.tap(find.byIcon(Icons.swap_vert));
      await tester.pump(); // No debounce wait — should evaluate immediately.

      // After swap, km is now the input; should not be showing idle state.
      expect(find.text('Enter an expression above.'), findsNothing);
    });
  });

  group('FreeformScreen — conformable-units button', () {
    final browseButtonFinder = find.byIcon(Icons.balance);

    testWidgets('button is present in AppBar', (tester) async {
      await tester.pumpWidget(buildApp());
      expect(browseButtonFinder, findsOneWidget);
    });

    testWidgets('button is disabled when freeformProvider is idle', (
      tester,
    ) async {
      await tester.pumpWidget(
        buildApp(freeformState: const EvaluationIdle()),
      );
      await tester.pump();
      final btn = tester.widget<IconButton>(
        find.widgetWithIcon(IconButton, Icons.balance),
      );
      expect(btn.onPressed, isNull);
    });

    testWidgets(
      'button is enabled when freeformProvider is EvaluationSuccess',
      (tester) async {
        await tester.pumpWidget(
          buildApp(
            freeformState: EvaluationSuccess(
              result: _stubQty,
              formattedResult: '= 5',
            ),
          ),
        );
        await tester.pump();
        final btn = tester.widget<IconButton>(
          find.widgetWithIcon(IconButton, Icons.balance),
        );
        expect(btn.onPressed, isNotNull);
      },
    );

    testWidgets(
      'button is enabled when freeformProvider is ConversionSuccess',
      (tester) async {
        await tester.pumpWidget(
          buildApp(
            freeformState: const ConversionSuccess(
              convertedValue: 2.0,
              formattedResult: '= 2 ft',
              formattedReciprocal: '= (1 / 0.5) ft',
              outputUnit: 'ft',
            ),
          ),
        );
        await tester.pump();
        final btn = tester.widget<IconButton>(
          find.widgetWithIcon(IconButton, Icons.balance),
        );
        expect(btn.onPressed, isNotNull);
      },
    );

    testWidgets(
      'button is enabled when freeformProvider is UnitDefinitionResult',
      (tester) async {
        await tester.pumpWidget(
          buildApp(
            freeformState: const UnitDefinitionResult(
              aliasLine: null,
              definitionLine: null,
              formattedResult: '= 8 bit',
            ),
          ),
        );
        await tester.pump();
        final btn = tester.widget<IconButton>(
          find.widgetWithIcon(IconButton, Icons.balance),
        );
        expect(btn.onPressed, isNotNull);
      },
    );

    testWidgets(
      'button is enabled when freeformProvider is FunctionConversionResult',
      (tester) async {
        await tester.pumpWidget(
          buildApp(
            freeformState: const FunctionConversionResult(
              functionName: 'tempC',
              formattedValue: '26.85',
            ),
          ),
        );
        await tester.pump();
        final btn = tester.widget<IconButton>(
          find.widgetWithIcon(IconButton, Icons.balance),
        );
        expect(btn.onPressed, isNotNull);
      },
    );

    testWidgets(
      'button is disabled when freeformProvider is FunctionDefinitionResult',
      (tester) async {
        await tester.pumpWidget(
          buildApp(
            freeformState: const FunctionDefinitionResult(
              label: 'tempC(x) =',
              expression: 'x + 273.15',
            ),
          ),
        );
        await tester.pump();
        final btn = tester.widget<IconButton>(
          find.widgetWithIcon(IconButton, Icons.balance),
        );
        expect(btn.onPressed, isNull);
      },
    );

    testWidgets(
      'button is enabled when freeformProvider is ReciprocalConversionSuccess',
      (tester) async {
        await tester.pumpWidget(
          buildApp(
            freeformState: const ReciprocalConversionSuccess(
              reciprocalInputLabel: '1 / mph',
              formattedResult: '= 2.2369363 s/m',
              formattedReciprocal: '= 0.44704 m/s',
              outputUnit: 's/m',
            ),
          ),
        );
        await tester.pump();
        final btn = tester.widget<IconButton>(
          find.widgetWithIcon(IconButton, Icons.balance),
        );
        expect(btn.onPressed, isNotNull);
      },
    );

    testWidgets(
      'button is disabled when freeformProvider is EvaluationError',
      (tester) async {
        await tester.pumpWidget(
          buildApp(
            freeformState: const EvaluationError(message: 'oops'),
          ),
        );
        await tester.pump();
        final btn = tester.widget<IconButton>(
          find.widgetWithIcon(IconButton, Icons.balance),
        );
        expect(btn.onPressed, isNull);
      },
    );
  });

  group('FreeformScreen — conformable-units modal', () {
    /// Evaluate [expression] and tap the balance button to open the modal.
    Future<void> openModal(WidgetTester tester, String expression) async {
      await tester.enterText(
        find.widgetWithText(TextField, 'Convert from'),
        expression,
      );
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pump();
      // Button is now enabled — tap it.
      await tester.tap(find.byIcon(Icons.balance));
      await tester.pumpAndSettle();
    }

    testWidgets('button opens conformable-units modal when state is valid', (
      tester,
    ) async {
      await tester.pumpWidget(buildApp());
      await openModal(tester, '5 m');
      expect(find.byType(DraggableScrollableSheet), findsOneWidget);
    });

    testWidgets(
      'modal opens after evaluation produces ReciprocalConversionSuccess',
      (tester) async {
        await tester.pumpWidget(buildApp());

        // Enter an input whose dimension is the reciprocal of the output.
        await tester.enterText(
          find.widgetWithText(TextField, 'Convert from'),
          'm/s',
        );
        await tester.enterText(
          find.widgetWithText(TextField, 'Convert to (optional)'),
          's/m',
        );
        await tester.testTextInput.receiveAction(TextInputAction.done);
        await tester.pump();

        await tester.tap(find.byIcon(Icons.balance));
        await tester.pumpAndSettle();

        // Reciprocal conversion succeeded — modal should open.
        expect(find.byType(DraggableScrollableSheet), findsOneWidget);
      },
    );

    testWidgets('modal does not open when evaluation errors', (tester) async {
      await tester.pumpWidget(buildApp());

      // Evaluate a valid expression first so the button becomes enabled.
      await tester.enterText(
        find.widgetWithText(TextField, 'Convert from'),
        '5 m',
      );
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pump();

      // Now change input to invalid — debounce hasn't fired so state is still valid.
      await tester.enterText(
        find.widgetWithText(TextField, 'Convert from'),
        '5 +',
      );
      // Do NOT wait for debounce — button is still enabled from previous state.

      await tester.tap(find.byIcon(Icons.balance));
      await tester.pumpAndSettle();

      // _showConformableModal evaluates current text ('5 +') → parse error → no modal.
      expect(find.byType(DraggableScrollableSheet), findsNothing);
    });

    testWidgets('modal opens for unit definition input (e.g. "byte")', (
      tester,
    ) async {
      await tester.pumpWidget(buildApp());
      await openModal(tester, 'byte');

      // Modal should open — 'byte' resolves to the digital-storage dimension.
      expect(find.byType(DraggableScrollableSheet), findsOneWidget);
      expect(find.text('bit'), findsOneWidget);
    });

    testWidgets('modal shows conformable entries for evaluated dimension', (
      tester,
    ) async {
      await tester.pumpWidget(buildApp());
      await openModal(tester, '5 bit');

      // Modal opened — 'bit' and 'byte' are visible digital-storage units.
      expect(find.byType(DraggableScrollableSheet), findsOneWidget);
      expect(find.text('bit'), findsOneWidget);
      expect(find.text('byte'), findsOneWidget);
    });

    testWidgets('primitive unit item shows [primitive unit] subtitle', (
      tester,
    ) async {
      await tester.pumpWidget(buildApp());
      await openModal(tester, '5 bit');
      expect(find.text('[primitive unit]'), findsWidgets);
    });

    testWidgets(
      'alias item shows "name = target" in title and target expression as subtitle',
      (tester) async {
        await tester.pumpWidget(buildApp());
        await openModal(tester, '5 bit');

        // 'B = byte' should appear as a title in the modal.
        expect(find.text('B = byte'), findsOneWidget);
        // The subtitle shows byte's definition expression.
        expect(find.text('8 bit'), findsWidgets);
      },
    );

    testWidgets('tapping entry fills empty Convert-to field', (tester) async {
      await tester.pumpWidget(buildApp());
      await openModal(tester, '5 bit');

      await tester.tap(find.text('byte'));
      await tester.pumpAndSettle();

      final outputField = tester.widget<TextField>(
        find.widgetWithText(TextField, 'byte'),
      );
      expect(outputField.controller?.text, 'byte');
    });

    testWidgets('tapping entry overwrites existing Convert-to text', (
      tester,
    ) async {
      await tester.pumpWidget(buildApp());

      await tester.enterText(
        find.widgetWithText(TextField, 'Convert from'),
        '5 bit',
      );
      await tester.enterText(
        find.widgetWithText(TextField, 'Convert to (optional)'),
        'byte',
      );
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pump();

      await tester.tap(find.byIcon(Icons.balance));
      await tester.pumpAndSettle();

      await tester.tap(find.text('bit'));
      await tester.pumpAndSettle();

      final outputField = tester.widget<TextField>(
        find.widgetWithText(TextField, 'bit'),
      );
      expect(outputField.controller?.text, 'bit');
    });

    testWidgets('unit list alias is listed and converts when tapped', (
      tester,
    ) async {
      await tester.pumpWidget(buildApp());
      await openModal(tester, 'm');

      final item = find.widgetWithText(ListTile, 'ftin');
      await tester.scrollUntilVisible(
        item,
        400,
        scrollable: find.descendant(
          of: find.byType(DraggableScrollableSheet),
          matching: find.byType(Scrollable),
        ),
        maxScrolls: 200,
      );
      await tester.pumpAndSettle();
      expect(
        find.descendant(of: item, matching: find.text('ft;in;1|8 in')),
        findsOneWidget,
      );

      await tester.tap(item);
      await tester.pumpAndSettle();

      expect(find.byType(DraggableScrollableSheet), findsNothing);
      final outputField = tester.widget<TextField>(
        find.widgetWithText(TextField, 'Convert to (optional)'),
      );
      expect(outputField.controller?.text, 'ftin');
      // Exact text: the history pane also shows the result, after its input.
      expect(find.text('= 3 ft + 3 in + 2.9606299 × 1|8 in'), findsOneWidget);
    });
  });

  group('FreeformScreen — history button', () {
    // The AppBar history button + modal is the compact-width affordance; at
    // medium/expanded the history lives in a side pane (see
    // freeform_two_pane_test.dart).  Force compact for this group.
    void useCompact(WidgetTester tester) {
      tester.view.devicePixelRatio = 1.0;
      tester.view.physicalSize = const Size(400, 800);
      addTearDown(tester.view.reset);
    }

    Finder findHistoryButton() => find.ancestor(
      of: find.byIcon(Icons.history),
      matching: find.byType(IconButton),
    );

    testWidgets('history button is present in AppBar', (tester) async {
      useCompact(tester);
      await tester.pumpWidget(buildApp());
      expect(find.byIcon(Icons.history), findsOneWidget);
    });

    testWidgets('history button is disabled when history is empty', (
      tester,
    ) async {
      useCompact(tester);
      await tester.pumpWidget(buildApp());
      final btn = tester.widget<IconButton>(findHistoryButton());
      expect(btn.onPressed, isNull);
    });

    testWidgets('history button is enabled after a successful evaluation', (
      tester,
    ) async {
      useCompact(tester);
      await tester.pumpWidget(buildApp());

      await tester.enterText(
        find.widgetWithText(TextField, 'Convert from'),
        '5 km',
      );
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pump();

      final btn = tester.widget<IconButton>(findHistoryButton());
      expect(btn.onPressed, isNotNull);
    });

    testWidgets(
      'history button is enabled after evaluation in on-submit mode',
      (tester) async {
        useCompact(tester);
        await pumpApp(
          tester,
          FreeformScreen(onNavigate: (_) {}),
          repos: await TestRepositories.create(
            initialPrefs: {'evaluationMode': 'onSubmit'},
          ),
        );

        await tester.enterText(
          find.widgetWithText(TextField, 'Convert from'),
          '5 km',
        );
        await tester.pump();

        // Debounce should NOT fire in on-submit mode — button still disabled.
        await tester.pump(const Duration(milliseconds: 600));
        expect(
          tester.widget<IconButton>(findHistoryButton()).onPressed,
          isNull,
        );

        // Tap Evaluate — should record entry.
        await tester.tap(find.widgetWithText(ElevatedButton, 'Evaluate'));
        await tester.pump();

        expect(
          tester.widget<IconButton>(findHistoryButton()).onPressed,
          isNotNull,
        );
      },
    );

    testWidgets('tapping history button opens modal', (tester) async {
      useCompact(tester);
      await tester.pumpWidget(buildApp());

      await tester.enterText(
        find.widgetWithText(TextField, 'Convert from'),
        '5 km',
      );
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pump();

      await tester.tap(find.byIcon(Icons.history));
      await tester.pumpAndSettle();

      expect(find.byType(DraggableScrollableSheet), findsOneWidget);
    });

    testWidgets('modal shows entry as "from = result" when result is set', (
      tester,
    ) async {
      useCompact(tester);
      await tester.pumpWidget(buildApp());

      await tester.enterText(
        find.widgetWithText(TextField, 'Convert from'),
        '5 miles',
      );
      await tester.enterText(
        find.widgetWithText(TextField, 'Convert to (optional)'),
        'km',
      );
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pump();

      await tester.tap(find.byIcon(Icons.history));
      await tester.pumpAndSettle();

      // Entry should show "5 miles = <result> km", not just "5 miles = km".
      expect(find.textContaining('5 miles = '), findsOneWidget);
      expect(find.text('5 miles = km'), findsNothing);
    });

    testWidgets('modal shows only from when result is empty', (tester) async {
      useCompact(tester);
      await tester.pumpWidget(buildApp());

      // tempF (bare function name) produces FunctionDefinitionResult with empty result.
      await tester.enterText(
        find.widgetWithText(TextField, 'Convert from'),
        'tempF',
      );
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pump();

      await tester.tap(find.byIcon(Icons.history));
      await tester.pumpAndSettle();

      expect(find.text('tempF'), findsWidgets);
      expect(find.textContaining('tempF = '), findsNothing);
    });

    testWidgets(
      'tapping a history entry restores both fields and closes modal',
      (tester) async {
        useCompact(tester);
        await tester.pumpWidget(buildApp());

        // Create a history entry.
        await tester.enterText(
          find.widgetWithText(TextField, 'Convert from'),
          '5 miles',
        );
        await tester.enterText(
          find.widgetWithText(TextField, 'Convert to (optional)'),
          'km',
        );
        await tester.testTextInput.receiveAction(TextInputAction.done);
        await tester.pump();

        // Clear the fields.
        await tester.tap(find.byIcon(Icons.clear));
        await tester.pump();

        // Open the modal and tap the entry.
        await tester.tap(find.byIcon(Icons.history));
        await tester.pumpAndSettle();
        await tester.tap(find.textContaining('5 miles = '));
        await tester.pumpAndSettle();

        // Modal should be dismissed.
        expect(find.byType(DraggableScrollableSheet), findsNothing);

        final inputField = tester.widget<TextField>(
          find.widgetWithText(TextField, '5 miles'),
        );
        expect(inputField.controller?.text, '5 miles');

        final outputField = tester.widget<TextField>(
          find.widgetWithText(TextField, 'km'),
        );
        expect(outputField.controller?.text, 'km');
      },
    );

    testWidgets('tapping a history entry triggers evaluation', (tester) async {
      useCompact(tester);
      await tester.pumpWidget(buildApp());

      await tester.enterText(
        find.widgetWithText(TextField, 'Convert from'),
        '5 km',
      );
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pump();

      // Clear fields.
      await tester.tap(find.byIcon(Icons.clear));
      await tester.pump();

      expect(find.text('Enter an expression above.'), findsOneWidget);

      await tester.tap(find.byIcon(Icons.history));
      await tester.pumpAndSettle();
      await tester.tap(find.textContaining('5 km = '));
      await tester.pumpAndSettle();

      expect(find.text('Enter an expression above.'), findsNothing);
    });
  });

  group('FreeformScreen — key panel', () {
    const symbols = freeformKeyPanelSymbols;

    testWidgets(
      'key panel contains all 10 symbols when Convert-from is focused',
      (tester) async {
        await tester.pumpWidget(buildApp());
        await tester.tap(find.widgetWithText(TextField, 'Convert from'));
        await tester
            .pump(); // postFrameCallback fires, setState marks tree dirty
        await tester.pump(); // rebuild renders panel
        for (final sym in symbols) {
          expect(
            find.widgetWithText(TextButton, sym),
            findsOneWidget,
            reason: 'Expected symbol button "$sym" in key panel',
          );
        }
      },
    );

    testWidgets(
      'key panel contains all 10 symbols when Convert-to is focused',
      (tester) async {
        await tester.pumpWidget(buildApp());
        await tester.tap(
          find.widgetWithText(TextField, 'Convert to (optional)'),
        );
        await tester.pump();
        await tester.pump();
        for (final sym in symbols) {
          expect(
            find.widgetWithText(TextButton, sym),
            findsOneWidget,
            reason: 'Expected symbol button "$sym" in key panel',
          );
        }
      },
    );

    test('the panel has ten keys in order, with ; last', () {
      expect(symbols, ['^', '*', '/', '|', '+', '-', '~', '(', ')', ';']);
    });

    test('the ; key is labelled "unit list separator"', () {
      expect(freeformKeyPanelLabels[';'], 'unit list separator');
    });

    test('every key panel symbol has a non-empty, non-glyph label', () {
      // Coverage guard: a symbol added to freeformKeyPanelSymbols without a
      // corresponding entry in freeformKeyPanelLabels fails here, so new keys
      // cannot silently ship without an accessible label.
      for (final sym in symbols) {
        final label = freeformKeyPanelLabels[sym];
        expect(label, isNotNull, reason: 'No label for symbol "$sym"');
        expect(label, isNotEmpty, reason: 'Empty label for symbol "$sym"');
        expect(
          label,
          isNot(sym),
          reason: 'Label for "$sym" is just the glyph',
        );
      }
    });

    testWidgets('focusing the * key exposes the label "multiply"', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();

      await tester.pumpWidget(buildApp());
      await tester.tap(find.widgetWithText(TextField, 'Convert from'));
      await tester.pump();
      await tester.pump();

      expect(find.bySemanticsLabel('multiply'), findsOneWidget);

      handle.dispose();
    });

    testWidgets(
      'every rendered key exposes its mapped semantics label (coverage)',
      (tester) async {
        // Render-level coverage: assert one semantics-labelled key per symbol,
        // guarding against a render path that bypasses the Semantics wrapper.
        final handle = tester.ensureSemantics();

        await tester.pumpWidget(buildApp());
        await tester.tap(find.widgetWithText(TextField, 'Convert from'));
        await tester.pump();
        await tester.pump();

        for (final sym in symbols) {
          final label = freeformKeyPanelLabels[sym]!;
          expect(
            find.bySemanticsLabel(label),
            findsOneWidget,
            reason: 'No semantics label "$label" for symbol "$sym"',
          );
          // The visible glyph is unchanged (no visual regression).
          expect(
            find.widgetWithText(TextButton, sym),
            findsOneWidget,
            reason: 'Glyph "$sym" no longer rendered',
          );
        }

        handle.dispose();
      },
    );

    testWidgets('key panel is not visible when neither field is focused', (
      tester,
    ) async {
      await tester.pumpWidget(buildApp());
      for (final sym in symbols) {
        expect(find.widgetWithText(TextButton, sym), findsNothing);
      }
    });

    testWidgets(
      'key panel disappears when focus leaves both fields (mobile)',
      (tester) async {
        await tester.pumpWidget(buildApp());

        // Focus a field so the panel appears.
        await tester.tap(find.widgetWithText(TextField, 'Convert from'));
        await tester.pump();
        await tester.pump();
        expect(find.widgetWithText(TextButton, '^'), findsOneWidget);

        // Dismiss focus programmatically (equivalent to tapping outside).
        FocusManager.instance.primaryFocus?.unfocus();
        await tester.pump();
        await tester.pump();
        expect(find.widgetWithText(TextButton, '^'), findsNothing);
      },
      // Focus-based visibility only applies on mobile; the variant ensures
      // _showPanel uses _anyFieldFocused rather than always returning true.
      variant: TargetPlatformVariant.only(TargetPlatform.android),
    );

    testWidgets('tapping a symbol inserts it at cursor in Convert-from', (
      tester,
    ) async {
      await tester.pumpWidget(buildApp());
      await tester.enterText(
        find.widgetWithText(TextField, 'Convert from'),
        '5 ft',
      );
      await tester.pump();

      await tester.tap(find.widgetWithText(TextButton, '^'));
      await tester.pump();

      final inputField = tester.widget<TextField>(
        find.widgetWithText(TextField, '5 ft^'),
      );
      expect(inputField.controller?.text, '5 ft^');
    });

    testWidgets('tapping a symbol inserts it at cursor in Convert-to', (
      tester,
    ) async {
      await tester.pumpWidget(buildApp());
      await tester.enterText(
        find.widgetWithText(TextField, 'Convert to (optional)'),
        'km',
      );
      await tester.pump();

      await tester.tap(find.widgetWithText(TextButton, '('));
      await tester.pump();

      final outputField = tester.widget<TextField>(
        find.widgetWithText(TextField, 'km('),
      );
      expect(outputField.controller?.text, 'km(');
    });

    testWidgets('tapping ; inserts a semicolon in Convert-to', (tester) async {
      await tester.pumpWidget(buildApp());
      await tester.enterText(
        find.widgetWithText(TextField, 'Convert to (optional)'),
        'ft',
      );
      await tester.pump();

      await tester.tap(find.widgetWithText(TextButton, ';'));
      await tester.pump();

      final outputField = tester.widget<TextField>(
        find.widgetWithText(TextField, 'ft;'),
      );
      expect(outputField.controller?.text, 'ft;');
      expect(outputField.controller?.selection.baseOffset, 3);
    });

    testWidgets('tapping a symbol replaces selected text', (tester) async {
      await tester.pumpWidget(buildApp());
      await tester.enterText(
        find.widgetWithText(TextField, 'Convert from'),
        '5 km',
      );
      tester.testTextInput.updateEditingValue(
        const TextEditingValue(
          text: '5 km',
          selection: TextSelection(baseOffset: 2, extentOffset: 4),
        ),
      );
      await tester.pump();

      await tester.tap(find.widgetWithText(TextButton, '*'));
      await tester.pump();

      final inputField = tester.widget<TextField>(
        find.widgetWithText(TextField, '5 *'),
      );
      expect(inputField.controller?.text, '5 *');
    });

    testWidgets(
      'insertion triggers debounced evaluation in real-time mode',
      (tester) async {
        await tester.pumpWidget(buildApp());
        await tester.tap(find.widgetWithText(TextField, 'Convert from'));
        await tester.pump();
        await tester.pump();

        await tester.tap(find.widgetWithText(TextButton, '+'));
        await tester.pump();

        // Before debounce fires: '+' has not been evaluated yet.
        expect(find.text('Enter an expression above.'), findsOneWidget);

        // After debounce (500 ms): evaluation runs; '+' alone is a parse
        // error so state becomes EvaluationError, not idle.
        await tester.pump(const Duration(milliseconds: 600));
        expect(find.text('Enter an expression above.'), findsNothing);
      },
    );

    testWidgets(
      'insertion does not trigger evaluation in on-submit mode',
      (tester) async {
        await pumpApp(
          tester,
          FreeformScreen(onNavigate: (_) {}),
          repos: await TestRepositories.create(
            initialPrefs: {'evaluationMode': 'onSubmit'},
          ),
        );

        await tester.tap(find.widgetWithText(TextField, 'Convert from'));
        await tester.pump();
        await tester.pump();

        await tester.tap(find.widgetWithText(TextButton, '+'));
        await tester.pump(const Duration(milliseconds: 600));

        // Still idle — no debounced evaluation in on-submit mode.
        expect(find.text('Enter an expression above.'), findsOneWidget);
      },
    );
  });

  group('FreeformScreen — idle example focus dismissal', () {
    // Helper: finds the "Try: <example>" text in the idle result area.
    Finder findIdleExample() => find.textContaining('Try:');

    // After unfocus(), Flutter returns focus to the nearest ancestor
    // FocusScopeNode (e.g., the Navigator scope) rather than null.
    // "No text field focused" means primaryFocus is null or a FocusScopeNode.
    bool noTextFieldFocused() {
      final focus = FocusManager.instance.primaryFocus;
      return focus == null || focus is FocusScopeNode;
    }

    testWidgets(
      'tapping idle example leaves no text field focused when no prior focus',
      (tester) async {
        await tester.pumpWidget(buildApp());

        // Verify idle display is visible with no prior focus.
        expect(findIdleExample(), findsOneWidget);

        await tester.tap(findIdleExample());
        await tester.pump();

        expect(noTextFieldFocused(), isTrue);
      },
    );

    testWidgets(
      'tapping idle example dismisses focus when Convert-from was focused',
      (tester) async {
        await tester.pumpWidget(buildApp());

        // Focus the Convert-from field without typing (state stays idle).
        await tester.tap(find.widgetWithText(TextField, 'Convert from'));
        await tester.pump();
        await tester.pump();
        expect(findIdleExample(), findsOneWidget);
        // A text field is now focused.
        expect(FocusManager.instance.primaryFocus, isNotNull);
        expect(
          FocusManager.instance.primaryFocus,
          isNot(isA<FocusScopeNode>()),
        );

        await tester.tap(findIdleExample());
        await tester.pump();

        expect(noTextFieldFocused(), isTrue);
      },
      variant: TargetPlatformVariant.only(TargetPlatform.android),
    );

    testWidgets(
      'tapping idle example dismisses focus when Convert-to was focused',
      (tester) async {
        await tester.pumpWidget(buildApp());

        // Focus the Convert-to field without typing (state stays idle).
        await tester.tap(
          find.widgetWithText(TextField, 'Convert to (optional)'),
        );
        await tester.pump();
        await tester.pump();
        expect(findIdleExample(), findsOneWidget);
        // A text field is now focused.
        expect(FocusManager.instance.primaryFocus, isNotNull);
        expect(
          FocusManager.instance.primaryFocus,
          isNot(isA<FocusScopeNode>()),
        );

        await tester.tap(findIdleExample());
        await tester.pump();

        expect(noTextFieldFocused(), isTrue);
      },
      variant: TargetPlatformVariant.only(TargetPlatform.android),
    );
  });

  group('FreeformScreen — predictive completion', () {
    final fromField = find.widgetWithText(TextField, 'Convert from');
    final toField = find.widgetWithText(TextField, 'Convert to (optional)');

    /// Finds the chip label [text] inside the completion area (and not the
    /// same text in an expression field).
    Finder chip(String text) => find.descendant(
      of: find.byType(CompletionArea),
      matching: find.text(text),
    );

    final chips = find.descendant(
      of: find.byType(CompletionArea),
      matching: find.byType(OutlinedButton),
    );

    /// Focuses [field] and types [text] into it.
    Future<void> type(WidgetTester tester, Finder field, String text) async {
      await tester.tap(field);
      await tester.pump();
      await tester.enterText(field, text);
      await tester.pump();
      await tester.pump();
    }

    testWidgets('Convert-from field shows suggestions when typing', (
      tester,
    ) async {
      await tester.pumpWidget(buildApp());
      expect(chips, findsNothing);

      await type(tester, fromField, 'kg');
      expect(chip('kg'), findsOneWidget);
    });

    testWidgets('Convert-to field shows suggestions when typing', (
      tester,
    ) async {
      await tester.pumpWidget(buildApp());

      await type(tester, toField, 'kg');
      expect(chip('kg'), findsOneWidget);
    });

    testWidgets('suggestions cleared when field loses focus', (tester) async {
      await tester.pumpWidget(buildApp());

      await type(tester, fromField, 'kg');
      expect(chips, findsWidgets);

      FocusManager.instance.primaryFocus?.unfocus();
      for (var i = 0; i < 4; i++) {
        await tester.pump();
      }
      expect(chips, findsNothing);
    });

    testWidgets('tapping suggestion updates expression', (tester) async {
      await tester.pumpWidget(buildApp());

      await type(tester, fromField, 'kilo');

      // Tap a completion suggestion (the "kilo-" prefix entry).
      expect(chip('kilo-'), findsOneWidget);
      await tester.tap(chip('kilo-'));
      for (var i = 0; i < 4; i++) {
        await tester.pump();
      }

      // Text field should now contain the selected identifier.
      expect(find.widgetWithText(TextField, 'kilo'), findsOneWidget);
    });

    testWidgets('tapping suggestion triggers evaluation in real-time mode', (
      tester,
    ) async {
      await tester.pumpWidget(buildApp());

      await type(tester, fromField, 'kilo');

      // Tap the "kilo-" prefix suggestion.
      await tester.tap(chip('kilo-'));
      // Allow debounce to fire.
      await tester.pump(const Duration(milliseconds: 600));

      // "kilo" is a valid prefix — result should not be the idle placeholder.
      expect(find.text('Enter an expression above.'), findsNothing);
    });

    testWidgets('only the focused field\'s suggestions are shown', (
      tester,
    ) async {
      await tester.pumpWidget(buildApp());

      await type(tester, fromField, 'kg');
      expect(chip('kg'), findsOneWidget);

      // The fields stay reachable while suggestions are showing.
      await type(tester, toField, 'met');
      expect(chip('kg'), findsNothing);
      expect(chip('meter'), findsOneWidget);
    });

    testWidgets('a suggestion is inserted into the focused field only', (
      tester,
    ) async {
      await tester.pumpWidget(buildApp());

      await type(tester, fromField, 'kg');
      await type(tester, toField, 'kilo');
      await tester.tap(chip('kilo-'));
      await tester.pump();

      expect(
        tester.widget<TextField>(fromField).controller!.text,
        'kg',
      );
      expect(tester.widget<TextField>(toField).controller!.text, 'kilo');
    });

    testWidgets(
      'suggestions sit between the result and the key panel and cover '
      'neither field nor the result',
      (tester) async {
        await tester.pumpWidget(buildApp());

        // A result to protect, then a token with many suggestions.
        await type(tester, fromField, '5 ft');
        await tester.pump(const Duration(milliseconds: 600));
        await type(tester, toField, 'me');
        await tester.pump(const Duration(milliseconds: 600));
        expect(chips, findsWidgets);

        final from = tester.getRect(fromField);
        final to = tester.getRect(toField);
        final result = tester.getRect(find.byType(ResultDisplay));
        final area = tester.getRect(find.byType(CompletionArea));
        final keyPanel = tester.getRect(find.widgetWithText(TextButton, '^'));

        // Everything above the area is fully on screen...
        final body = tester.getRect(find.byType(ReadableWidth));
        expect(from.top, greaterThanOrEqualTo(body.top));
        expect(from.bottom, lessThan(to.top));
        expect(to.bottom, lessThan(result.top));
        // ...and the area starts below the result and ends at the key panel.
        expect(area.top, greaterThanOrEqualTo(result.bottom));
        expect(area.bottom, lessThanOrEqualTo(keyPanel.top));
        expect(area.height, greaterThanOrEqualTo(48));

        // No visible chip overlaps a field or the result.
        for (final element in chips.evaluate()) {
          final box = element.renderObject! as RenderBox;
          final rect = box.localToGlobal(Offset.zero) & box.size;
          expect(rect.overlaps(from), isFalse);
          expect(rect.overlaps(to), isFalse);
          expect(rect.overlaps(result), isFalse);
        }
      },
    );

    testWidgets('showing suggestions does not move the fields or result', (
      tester,
    ) async {
      await tester.pumpWidget(buildApp());

      await type(tester, fromField, '5 ');
      await tester.pump(const Duration(milliseconds: 600));
      expect(chips, findsNothing);
      final toBefore = tester.getRect(toField);
      final resultBefore = tester.getRect(find.byType(ResultDisplay));

      // On-submit style: change the text without waiting for the debounce,
      // so the result is the same widget content before and after.
      await tester.enterText(fromField, '5 me');
      await tester.pump();
      expect(chips, findsWidgets);
      expect(tester.getRect(toField), toBefore);
      expect(tester.getRect(find.byType(ResultDisplay)), resultBefore);
    });

    testWidgets('on a short screen the area keeps one chip line and the '
        'content scrolls', (tester) async {
      tester.view.devicePixelRatio = 1.0;
      tester.view.physicalSize = const Size(400, 300);
      addTearDown(tester.view.reset);

      await tester.pumpWidget(buildApp());
      await type(tester, fromField, 'me');

      final area = tester.getRect(find.byType(CompletionArea));
      final keyPanel = tester.getRect(find.widgetWithText(TextButton, '^'));
      expect(area.height, 48);
      expect(area.bottom, lessThanOrEqualTo(keyPanel.top));
      expect(chips, findsWidgets);

      // The content above is cut short and can scroll.
      final content = find
          .ancestor(of: fromField, matching: find.byType(Scrollable))
          .first;
      expect(
        tester.state<ScrollableState>(content).position.maxScrollExtent,
        greaterThan(0),
      );
      expect(tester.takeException(), isNull);
    });

    testWidgets('on a wide pane the area lines up with the fields', (
      tester,
    ) async {
      tester.view.devicePixelRatio = 1.0;
      tester.view.physicalSize = const Size(1400, 800);
      addTearDown(tester.view.reset);

      await tester.pumpWidget(buildApp());
      await type(tester, fromField, 'me');

      final from = tester.getRect(fromField);
      final area = tester.getRect(find.byType(CompletionArea));
      expect(area.width, kReadableMaxWidth);
      // The fields are inset from the content edge by its 16 dp padding, and
      // the chips by the same amount.
      expect(area.left, from.left - 16);
      expect(area.right, from.right + 16);
      expect(tester.getRect(chips.first).left, from.left);
    });
  });

  group('FreeformScreen — idle example tap-to-fill', () {
    testWidgets(
      'tapping example without output fills only Convert-from field',
      (tester) async {
        await tester.pumpWidget(
          buildApp(
            freeformState: const EvaluationIdle(
              example: FreeformExample(inputExpression: '60 mph'),
            ),
          ),
        );

        await tester.tap(find.textContaining('Try:'));
        await tester.pump();

        // Convert-from is filled with the example expression.
        final inputField = tester.widget<TextField>(
          find.widgetWithText(TextField, '60 mph'),
        );
        expect(inputField.controller?.text, '60 mph');

        // Convert-to is not modified — the label placeholder is still visible.
        expect(
          find.widgetWithText(TextField, 'Convert to (optional)'),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      'tapping example with output fills both Convert-from and Convert-to',
      (tester) async {
        await tester.pumpWidget(
          buildApp(
            freeformState: const EvaluationIdle(
              example: FreeformExample(
                inputExpression: '1|2 gallon',
                outputExpression: 'ml',
              ),
            ),
          ),
        );

        await tester.tap(find.textContaining('Try:'));
        await tester.pump();

        // Convert-from is filled.
        final inputField = tester.widget<TextField>(
          find.widgetWithText(TextField, '1|2 gallon'),
        );
        expect(inputField.controller?.text, '1|2 gallon');

        // Convert-to is filled with the output expression.
        final outputField = tester.widget<TextField>(
          find.widgetWithText(TextField, 'ml'),
        );
        expect(outputField.controller?.text, 'ml');
      },
    );
  });

  group('FreeformScreen — copying the result', () {
    testWidgets('a long press on the result copies it', (tester) async {
      final copied = <String?>[];
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        (call) async {
          if (call.method == 'Clipboard.setData') {
            copied.add((call.arguments as Map)['text'] as String?);
          }
          return null;
        },
      );
      addTearDown(
        () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          SystemChannels.platform,
          null,
        ),
      );
      await tester.pumpWidget(buildApp());
      await tester.enterText(
        find.widgetWithText(TextField, 'Convert from'),
        'tempF(68)',
      );
      await tester.enterText(
        find.widgetWithText(TextField, 'Convert to (optional)'),
        'tempC',
      );
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pumpAndSettle();
      expect(find.text('tempC(20)'), findsOneWidget);
      // Keep the cursor in a field, to check that a long press leaves it there.
      await tester.showKeyboard(find.widgetWithText(TextField, 'tempF(68)'));
      await tester.pump();
      final focus = FocusManager.instance.primaryFocus;

      await tester.longPress(find.byType(ResultDisplay));
      await tester.pump();

      expect(copied, ['20']);
      expect(find.text('tempC(20)'), findsOneWidget);
      expect(find.widgetWithText(TextField, 'tempF(68)'), findsOneWidget);
      expect(find.widgetWithText(TextField, 'tempC'), findsOneWidget);
      expect(FocusManager.instance.primaryFocus, same(focus));
    });
  });
}

// ---------------------------------------------------------------------------
// Test helpers
// ---------------------------------------------------------------------------

final _stubQty = Quantity(1.0, Dimension.dimensionless);

class _StubFreeformNotifier extends FreeformNotifier {
  final EvaluationResult _initial;
  _StubFreeformNotifier(this._initial);

  @override
  EvaluationResult build() => _initial;
}
