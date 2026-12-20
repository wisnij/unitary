import 'package:material_ui/material_ui.dart';

/// A notice about how a freeform result was obtained, such as
/// "reciprocal conversion" or "rounded down to nearest 1|8in".
///
/// Every notice in the result display goes through this widget, so all
/// notices share one style: an info icon and the text, both in the theme's
/// tertiary color.  Callers pass only the text.  Long text wraps within the
/// available width.
class ResultNotice extends StatelessWidget {
  /// The notice text.
  final String text;

  const ResultNotice(this.text, {super.key});

  @override
  Widget build(BuildContext context) {
    final color = Theme.of(context).colorScheme.tertiary;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(Icons.info_outline, color: color, size: 16),
        const SizedBox(width: 4),
        Flexible(
          child: Text(
            text,
            style: TextStyle(color: color, fontSize: 14),
          ),
        ),
      ],
    );
  }
}
