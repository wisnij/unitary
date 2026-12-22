import 'package:flutter/semantics.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:unitary/features/worksheet/presentation/widgets/copy_value_gesture.dart';
import 'package:unitary/features/worksheet/presentation/widgets/unit_list_field.dart';

/// Hosts a [UnitListField] and keeps its text in step with [onChanged], as
/// the worksheet screen does through the worksheet state.
class _Host extends StatefulWidget {
  const _Host({
    required this.members,
    this.memberNames,
    required this.initialText,
    required this.width,
    required this.isError,
    required this.isSource,
    required this.onCopy,
  });

  final List<String> members;
  final List<String>? memberNames;
  final String initialText;
  final double width;
  final bool isError;
  final bool isSource;
  final ValueChanged<String> onCopy;

  @override
  State<_Host> createState() => _HostState();
}

class _HostState extends State<_Host> {
  late String text = widget.initialText;
  final changes = <String>[];

  void setText(String value) => setState(() => text = value);

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      home: Scaffold(
        body: Center(
          child: SizedBox(
            width: widget.width,
            child: UnitListField(
              rowLabel: 'foot-inch',
              members: widget.members,
              memberNames: widget.memberNames,
              text: text,
              isError: widget.isError,
              isSource: widget.isSource,
              onChanged: (value) {
                changes.add(value);
                setState(() => text = value);
              },
              onCopy: widget.onCopy,
            ),
          ),
        ),
      ),
    );
  }
}

void main() {
  Future<_HostState> pumpField(
    WidgetTester tester, {
    List<String> members = const ['ft', 'in'],
    List<String>? memberNames,
    String text = '',
    double width = 300,
    bool isError = false,
    bool isSource = false,
    ValueChanged<String>? onCopy,
  }) async {
    await tester.pumpWidget(
      _Host(
        members: members,
        memberNames: memberNames,
        initialText: text,
        width: width,
        isError: isError,
        isSource: isSource,
        onCopy: onCopy ?? (_) {},
      ),
    );
    await tester.pump();
    return tester.state<_HostState>(find.byType(_Host));
  }

  Finder segments() => find.byType(TextField);

  TextField segment(WidgetTester tester, int index) =>
      tester.widget<TextField>(segments().at(index));

  /// The unit text shown after segment [index], which the screen reader
  /// skips.
  String? unitOf(WidgetTester tester, int index) {
    final suffix = segment(tester, index).decoration!.suffix;
    return suffix is ExcludeSemantics ? (suffix.child as Text?)?.data : null;
  }

  double segmentWidth(WidgetTester tester, int index) =>
      tester.getSize(segments().at(index)).width;

  group('formatUnitListSegments', () {
    test('writes the segments as a sum', () {
      expect(
        formatUnitListSegments(['3', '3.3700787'], ['ft', 'in']),
        '3 ft + 3.3700787 in',
      );
    });

    test('leaves out empty and zero segments', () {
      expect(formatUnitListSegments(['0', '3'], ['ft', 'in']), '3 in');
      expect(formatUnitListSegments(['', '15'], ['ft', 'in']), '15 in');
    });

    test('joins negative parts with a minus sign', () {
      expect(
        formatUnitListSegments(['-5', '-3'], ['ft', 'in']),
        '-5 ft - 3 in',
      );
    });

    test('keeps the sign of the first part', () {
      expect(formatUnitListSegments(['0', '-3'], ['ft', 'in']), '-3 in');
    });

    test('writes symbol units without a space', () {
      expect(
        formatUnitListSegments(['45', '30', '0'], ['°', '′', '″']),
        '45° + 30′',
      );
    });

    test('marks fraction members as multipliers', () {
      expect(
        formatUnitListSegments(['1', '2'], ['in', '1|8 in']),
        '1 in + 2 × 1|8 in',
      );
    });

    test('gives zero of the last member when every part is zero', () {
      expect(formatUnitListSegments(['0', '0'], ['ft', 'in']), '0 in');
      expect(formatUnitListSegments(['', '0'], ['ft', 'in']), '0 in');
    });

    test('gives null when every segment is empty', () {
      expect(formatUnitListSegments(['', ' '], ['ft', 'in']), isNull);
    });
  });

  group('segments', () {
    testWidgets('one segment per member, showing the text', (tester) async {
      await pumpField(tester, text: '3;3.3700787');
      expect(segments(), findsNWidgets(2));
      expect(segment(tester, 0).controller!.text, '3');
      expect(segment(tester, 1).controller!.text, '3.3700787');
    });

    testWidgets('word units are spaced', (tester) async {
      await pumpField(tester, text: '3;3');
      expect(unitOf(tester, 0), ' ft');
      expect(unitOf(tester, 1), ' in');
    });

    testWidgets('symbol units are not spaced', (tester) async {
      await pumpField(tester, members: ['°', '′', '″'], text: '45;30;0');
      expect(unitOf(tester, 0), '°');
      expect(unitOf(tester, 1), '′');
      expect(unitOf(tester, 2), '″');
    });

    testWidgets('units show while the segments are empty', (tester) async {
      await pumpField(tester, text: ';');
      for (final i in [0, 1]) {
        expect(
          segment(tester, i).decoration!.floatingLabelBehavior,
          FloatingLabelBehavior.always,
        );
      }
      for (final unit in [' ft', ' in']) {
        final fade = tester.widget<AnimatedOpacity>(
          find
              .ancestor(
                of: find.text(unit),
                matching: find.byType(AnimatedOpacity),
              )
              .first,
        );
        expect(fade.opacity, 1);
      }
    });

    testWidgets('fraction members are marked as multipliers', (tester) async {
      await pumpField(tester, members: ['in', '1|8 in'], text: '1;2');
      expect(unitOf(tester, 1), ' × 1|8 in');
    });

    testWidgets('numbers are right-aligned', (tester) async {
      await pumpField(tester, text: '3;3');
      expect(segment(tester, 0).textAlign, TextAlign.right);
      expect(segment(tester, 1).textAlign, TextAlign.right);
    });

    testWidgets('a short text is padded with empty segments', (tester) async {
      await pumpField(tester, text: '5');
      expect(segment(tester, 0).controller!.text, '5');
      expect(segment(tester, 1).controller!.text, '');
    });

    testWidgets('a long text is truncated to the members', (tester) async {
      await pumpField(tester, text: '5;3;1');
      expect(segment(tester, 0).controller!.text, '5');
      expect(segment(tester, 1).controller!.text, '3');
    });

    testWidgets('new text from outside replaces the segments', (tester) async {
      final host = await pumpField(tester, text: '3;3');
      host.setText('1;0');
      await tester.pump();
      expect(segment(tester, 0).controller!.text, '1');
      expect(segment(tester, 1).controller!.text, '0');
    });
  });

  group('editing', () {
    testWidgets('a keystroke sends the joined text', (tester) async {
      final host = await pumpField(tester, text: '3;3.3700787');
      await tester.enterText(segments().first, '4');
      expect(host.changes.last, '4;3.3700787');
      expect(segment(tester, 1).controller!.text, '3.3700787');
    });

    testWidgets('next moves to the following segment', (tester) async {
      await pumpField(tester, members: ['hr', 'min', 'sec'], text: '1;0;5');
      await tester.showKeyboard(segments().first);
      expect(segment(tester, 0).textInputAction, TextInputAction.next);

      await tester.testTextInput.receiveAction(TextInputAction.next);
      await tester.pump();
      expect(segment(tester, 1).focusNode!.hasFocus, isTrue);
    });

    testWidgets('the last segment has no input action set', (tester) async {
      await pumpField(tester, members: ['hr', 'min', 'sec'], text: '1;0;5');
      expect(segment(tester, 2).textInputAction, isNull);
    });
  });

  group('widths', () {
    testWidgets('the first segment takes the remaining width', (tester) async {
      await pumpField(
        tester,
        members: ['lb', 'oz'],
        text: '2;3.27',
        width: 400,
      );
      final first = segmentWidth(tester, 0);
      final last = segmentWidth(tester, 1);
      expect(last, lessThan(first));
      expect(find.byType(SingleChildScrollView), findsNothing);

      await tester.pumpWidget(const SizedBox());
      await pumpField(
        tester,
        members: ['lb', 'oz'],
        text: '2;3.27',
        width: 500,
      );
      expect(segmentWidth(tester, 0), closeTo(first + 100, 0.5));
      expect(segmentWidth(tester, 1), last);
    });

    testWidgets('a three-member row sizes every segment but the first', (
      tester,
    ) async {
      await pumpField(
        tester,
        members: ['hr', 'min', 'sec'],
        text: '1;2;3',
        width: 400,
      );
      expect(segmentWidth(tester, 1), lessThan(segmentWidth(tester, 0)));
      expect(segmentWidth(tester, 2), lessThan(segmentWidth(tester, 0)));
    });

    testWidgets('a short segment keeps a 48 dp touch target', (tester) async {
      await pumpField(tester, members: ['°', '′'], text: ';');
      expect(segmentWidth(tester, 1), 48);
    });

    testWidgets('a trailing segment widens as the user types', (tester) async {
      await pumpField(tester, text: '1;3');
      final firstBefore = segmentWidth(tester, 0);
      final before = segmentWidth(tester, 1);
      await tester.enterText(segments().last, '123456');
      await tester.pump();
      expect(segmentWidth(tester, 1), greaterThan(before));
      expect(segmentWidth(tester, 0), lessThan(firstBefore));
    });
  });

  group('scrolling', () {
    const timeMembers = ['year', 'day', 'hr', 'min', 'sec'];

    Finder rowScrollable() => find
        .descendant(
          of: find.byType(SingleChildScrollView),
          matching: find.byType(Scrollable),
        )
        .first;

    Matcher fades({required bool left, required bool right}) =>
        isA<UnitListEdgeFade>()
            .having((f) => f.fadeLeft, 'fadeLeft', left)
            .having((f) => f.fadeRight, 'fadeRight', right);

    UnitListEdgeFade edgeFade(WidgetTester tester) =>
        tester.widget<UnitListEdgeFade>(find.byType(UnitListEdgeFade));

    testWidgets('a fitting row does not scroll or fade', (tester) async {
      await pumpField(tester, text: '3;3');
      expect(find.byType(SingleChildScrollView), findsNothing);
      expect(find.byType(UnitListEdgeFade), findsNothing);
    });

    testWidgets('an overflowing row starts at the left with a right fade', (
      tester,
    ) async {
      await pumpField(
        tester,
        members: timeMembers,
        text: '1;2;3;4;5.5',
        width: 150,
      );
      final scrollable = tester.state<ScrollableState>(rowScrollable());
      expect(scrollable.position.pixels, 0);
      expect(edgeFade(tester), fades(left: false, right: true));
    });

    testWidgets('a row scrolled partway fades both edges', (tester) async {
      await pumpField(
        tester,
        members: timeMembers,
        text: '1;2;3;4;5.5',
        width: 150,
      );
      tester.state<ScrollableState>(rowScrollable()).position.jumpTo(20);
      await tester.pump();
      expect(edgeFade(tester), fades(left: true, right: true));
    });

    testWidgets('a row scrolled to the end fades only the left edge', (
      tester,
    ) async {
      await pumpField(
        tester,
        members: timeMembers,
        text: '1;2;3;4;5.5',
        width: 150,
      );
      final position = tester.state<ScrollableState>(rowScrollable()).position;
      position.jumpTo(position.maxScrollExtent);
      await tester.pump();
      expect(edgeFade(tester), fades(left: true, right: false));
    });

    testWidgets('a focused clipped segment is scrolled into view', (
      tester,
    ) async {
      await pumpField(
        tester,
        members: timeMembers,
        text: '1;2;3;4;5.5',
        width: 200,
      );
      await tester.showKeyboard(segments().last);
      await tester.pumpAndSettle();

      final box = tester.getRect(find.byType(UnitListField));
      final last = tester.getRect(segments().last);
      expect(last.right, lessThanOrEqualTo(box.right + 0.5));
      expect(last.left, greaterThanOrEqualTo(box.left - 0.5));
    });
  });

  group('copy', () {
    late List<String> copied;

    setUp(() => copied = []);

    testWidgets('a long press copies the row as a sum', (tester) async {
      await pumpField(tester, text: '3;3.3700787', onCopy: copied.add);
      await tester.longPress(segments().last);
      await tester.pumpAndSettle();
      expect(copied, ['3 ft + 3.3700787 in']);
      // The copy gesture wins over the text field's own long press, so the
      // field neither takes focus nor selects its text.
      expect(segment(tester, 1).focusNode!.hasFocus, isFalse);
      expect(segment(tester, 1).controller!.selection.isCollapsed, isTrue);
    });

    testWidgets('a long press on the focused segment selects text', (
      tester,
    ) async {
      await pumpField(tester, text: '3;3.3700787', onCopy: copied.add);
      await tester.tap(segments().last);
      await tester.pumpAndSettle();
      await tester.longPress(segments().last);
      await tester.pumpAndSettle();
      expect(copied, isEmpty);
      expect(segment(tester, 1).controller!.selection.isCollapsed, isFalse);
    });

    testWidgets('a long press on another segment of the focused row copies', (
      tester,
    ) async {
      await pumpField(tester, text: '3;3.3700787', onCopy: copied.add);
      await tester.tap(segments().last);
      await tester.pumpAndSettle();
      await tester.longPress(segments().first);
      await tester.pumpAndSettle();
      expect(copied, ['3 ft + 3.3700787 in']);
    });

    testWidgets('a tap still focuses the segment', (tester) async {
      await pumpField(tester, text: '3;3', onCopy: copied.add);
      await tester.tap(segments().last);
      await tester.pumpAndSettle();
      expect(segment(tester, 1).focusNode!.hasFocus, isTrue);
      expect(copied, isEmpty);
    });

    testWidgets('a long press on an empty row copies nothing', (tester) async {
      await pumpField(tester, text: ';', onCopy: copied.add);
      await tester.longPress(segments().first);
      await tester.pumpAndSettle();
      expect(copied, isEmpty);
    });

    testWidgets('every segment exposes a Copy value action', (tester) async {
      final handle = tester.ensureSemantics();
      await pumpField(tester, text: '0;3', onCopy: copied.add);

      final actionId = CustomSemanticsAction.getIdentifier(
        const CustomSemanticsAction(label: 'Copy value'),
      );
      final nodes = <SemanticsNode>[];
      void visit(SemanticsNode node) {
        if (node.getSemanticsData().customSemanticsActionIds?.contains(
              actionId,
            ) ??
            false) {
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
      expect(nodes, hasLength(2));

      nodes.last.owner!.performAction(
        nodes.last.id,
        SemanticsAction.customAction,
        actionId,
      );
      await tester.pump();
      expect(copied, ['3 in']);

      handle.dispose();
    });

    testWidgets('copying an empty row copies nothing', (tester) async {
      final handle = tester.ensureSemantics();
      await pumpField(tester, text: ';', onCopy: copied.add);
      final node = tester.getSemantics(find.byType(CopyValueGesture).first);
      final actionId = CustomSemanticsAction.getIdentifier(
        const CustomSemanticsAction(label: 'Copy value'),
      );
      node.owner!.performAction(
        node.id,
        SemanticsAction.customAction,
        actionId,
      );
      await tester.pump();
      expect(copied, isEmpty);
      handle.dispose();
    });
  });

  group('errors', () {
    testWidgets('the message is drawn over empty segments', (tester) async {
      await pumpField(tester, text: 'wrong unit type', isError: true);
      expect(find.text('wrong unit type'), findsOneWidget);
      expect(find.byIcon(Icons.error_outline), findsOneWidget);
      expect(segment(tester, 0).controller!.text, '');
      expect(segment(tester, 1).controller!.text, '');
      expect(find.byType(UnitListSegmentDivider), findsNothing);
    });

    testWidgets('focus reveals the segments', (tester) async {
      await pumpField(tester, text: 'wrong unit type', isError: true);
      await tester.showKeyboard(segments().first);
      await tester.pump();
      expect(find.text('wrong unit type'), findsNothing);
      expect(find.byType(UnitListSegmentDivider), findsOneWidget);
    });

    testWidgets('the error keeps the normal height', (tester) async {
      await pumpField(tester, text: '3;3');
      final normal = tester.getSize(find.byType(UnitListField)).height;
      await pumpField(tester, text: 'wrong unit type', isError: true);
      expect(tester.getSize(find.byType(UnitListField)).height, normal);
    });

    testWidgets('the error is exposed to assistive technology', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      await pumpField(tester, text: 'wrong unit type', isError: true);

      expect(find.bySemanticsLabel('Error'), findsOneWidget);
      var invalid = 0;
      void visit(SemanticsNode node) {
        final data = node.getSemanticsData();
        if (data.flagsCollection.isTextField &&
            data.validationResult == SemanticsValidationResult.invalid) {
          invalid++;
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
      expect(invalid, 2);

      handle.dispose();
    });
  });

  group('semantics', () {
    testWidgets('each segment is labelled with the row and member', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      await pumpField(tester, text: '3;3');
      expect(find.bySemanticsLabel('foot-inch, ft'), findsOneWidget);
      expect(find.bySemanticsLabel('foot-inch, in'), findsOneWidget);
      handle.dispose();
    });

    testWidgets('segments are labelled with the member names when given', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      await pumpField(tester, memberNames: ['foot', 'inch'], text: '3;3');
      expect(find.bySemanticsLabel('foot-inch, foot'), findsOneWidget);
      expect(find.bySemanticsLabel('foot-inch, inch'), findsOneWidget);
      // The units on screen are still the member texts.
      expect(find.text(' ft'), findsOneWidget);
      handle.dispose();
    });

    testWidgets('the units are not separate screen reader items', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      await pumpField(tester, text: '3;3');
      // The units still show on screen.
      expect(find.text(' ft'), findsOneWidget);
      expect(find.text(' in'), findsOneWidget);
      // Each segment's label already names its unit, so the unit text is
      // not an item of its own.
      final labels = [
        for (final node in tester.semantics.simulatedAccessibilityTraversal())
          node.label,
      ];
      expect(
        labels.where((l) => l.trim() == 'ft' || l.trim() == 'in'),
        isEmpty,
      );
      handle.dispose();
    });
  });
}
