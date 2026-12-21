import 'package:flutter/gestures.dart';
import 'package:flutter/semantics.dart' show CustomSemanticsAction;
import 'package:material_ui/material_ui.dart';

/// Copies a worksheet value when [child], a value field, is long-pressed,
/// and offers the same copy as a "Copy value" action to assistive
/// technology.
///
/// A text field claims a long press for itself, to select text, after
/// [kLongPressTimeout].  A plain [GestureDetector] around the field waits
/// just as long and always loses, because the field's timer starts first.
/// This widget recognizes the long press after [timeout], which is shorter,
/// so the copy wins: the field then neither takes focus nor selects its
/// text.  Double-tapping still selects text in the field.
///
/// While the focus is inside [child], a long press is left to the field, so
/// it selects text and shows the usual text menu.
class CopyValueGesture extends StatelessWidget {
  const CopyValueGesture({
    super.key,
    required this.onCopy,
    required this.child,
  });

  /// How long a press must last to copy.  This is Android's default
  /// long-press timeout, and is shorter than [kLongPressTimeout].
  static const Duration timeout = Duration(milliseconds: 400);

  /// Called when the user asks to copy the value.
  final VoidCallback onCopy;

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      customSemanticsActions: {
        const CustomSemanticsAction(label: 'Copy value'): onCopy,
      },
      child: RawGestureDetector(
        gestures: {
          _CopyLongPressRecognizer:
              GestureRecognizerFactoryWithHandlers<_CopyLongPressRecognizer>(
                () => _CopyLongPressRecognizer(
                  isAllowed: () => !_hasFocusInside(context),
                  debugOwner: this,
                ),
                (recognizer) {
                  recognizer.onLongPress = () {
                    Feedback.forLongPress(context);
                    onCopy();
                  };
                },
              ),
        },
        child: child,
      ),
    );
  }

  /// Whether the primary focus is inside the subtree of [context].
  static bool _hasFocusInside(BuildContext context) {
    final focused = FocusManager.instance.primaryFocus?.context;
    if (focused == null) {
      return false;
    }
    if (focused == context) {
      return true;
    }
    var inside = false;
    focused.visitAncestorElements((element) {
      inside = element == context;
      return !inside;
    });
    return inside;
  }
}

/// A long press recognizer that ignores presses while [isAllowed] is false.
class _CopyLongPressRecognizer extends LongPressGestureRecognizer {
  _CopyLongPressRecognizer({required this.isAllowed, super.debugOwner})
    : super(duration: CopyValueGesture.timeout);

  /// Checked when each press starts.
  final bool Function() isAllowed;

  @override
  bool isPointerAllowed(PointerDownEvent event) =>
      isAllowed() && super.isPointerAllowed(event);
}
