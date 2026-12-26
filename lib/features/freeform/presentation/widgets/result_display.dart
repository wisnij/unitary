import 'package:flutter/semantics.dart' show CustomSemanticsAction;
import 'package:material_ui/material_ui.dart';

import '../../../../shared/utils/copy_to_clipboard.dart';
import '../../../../shared/utils/quantity_formatter.dart';
import '../../data/idle_examples.dart';
import '../../state/freeform_state.dart';
import 'result_notice.dart';

/// The spoken form of [result], used as the accessible label of the
/// live-region result display so a screen reader announces each settled
/// evaluation.
///
/// Labels are composed from each variant's display strings via [formatSpeech]
/// (structural symbols worded, exponents spoken), with multi-line variants
/// joined as sentences.  Success-type states begin with "Result: " and the
/// error state with "Error: ", so the announcement is distinguishable from
/// the screen reader's echo of the typed input that precedes it.  The switch
/// is exhaustive over the sealed [EvaluationResult] type so a new variant
/// cannot ship without a spoken form.
String resultSpeechLabel(EvaluationResult result) {
  return switch (result) {
    EvaluationIdle(:final example) => _idleSpeech(example),
    EvaluationSuccess(:final formattedResult) =>
      'Result: ${formatSpeech(formattedResult)}',
    ConversionSuccess(:final formattedResult, :final formattedReciprocal) =>
      'Result: ${formatSpeech(formattedResult)}. '
          '${formatSpeech(formattedReciprocal)}',
    UnitDefinitionResult(
      :final aliasLine,
      :final definitionLine,
      :final formattedResult,
    ) =>
      'Result: ${[aliasLine, definitionLine, formattedResult].nonNulls.map(formatSpeech).join('. ')}',
    FunctionDefinitionResult(:final label, :final expression) =>
      'Result: ${formatSpeech('$label ${expression ?? 'not available'}')}',
    FunctionConversionResult(:final functionName, :final formattedValue) =>
      'Result: ${formatSpeech('$functionName($formattedValue)')}',
    ReciprocalConversionSuccess(
      :final reciprocalInputLabel,
      :final formattedResult,
      :final formattedReciprocal,
    ) =>
      'Result: reciprocal conversion. ${formatSpeech(reciprocalInputLabel)}. '
          '${formatSpeech(formattedResult)}. '
          '${formatSpeech(formattedReciprocal)}',
    UnitListConversionResult(:final formattedResult, :final roundingNote) =>
      'Result: ${formatSpeech(formattedResult)}'
          '${roundingNote == null ? '' : '. ${formatSpeech(roundingNote)}'}',
    UnitListDefinitionResult(:final label, :final definition) =>
      'Result: ${formatSpeech('$label $definition')}',
    EvaluationError(:final message) => 'Error: $message',
  };
}

String _idleSpeech(FreeformExample? example) {
  const instruction = 'Enter an expression above.';
  if (example == null) {
    return instruction;
  }
  final hint = example.outputExpression != null
      ? '${example.inputExpression} to ${example.outputExpression}'
      : example.inputExpression;
  return '$instruction Try: ${formatSpeech(hint)}';
}

/// The text to copy for [result], or null when there is no result to copy.
///
/// This is the line that [ResultDisplay] shows in its larger font, without a
/// leading `"= "`.  For a function conversion, it is only the value: `20` for
/// `tempC(20)`.  The switch is exhaustive over the sealed [EvaluationResult]
/// type so a new variant cannot ship without a decision on what it copies.
String? primaryResultText(EvaluationResult result) {
  final line = switch (result) {
    EvaluationSuccess(:final formattedResult) => formattedResult,
    ConversionSuccess(:final formattedResult) => formattedResult,
    ReciprocalConversionSuccess(:final formattedResult) => formattedResult,
    UnitDefinitionResult(:final formattedResult) => formattedResult,
    UnitListConversionResult(:final formattedResult) => formattedResult,
    FunctionConversionResult(:final formattedValue) => formattedValue,
    FunctionDefinitionResult(:final expression) => expression,
    UnitListDefinitionResult(:final definition) => definition,
    EvaluationIdle() => null,
    EvaluationError() => null,
  };
  const prefix = '= ';
  return line != null && line.startsWith(prefix)
      ? line.substring(prefix.length)
      : line;
}

/// Displays the evaluation result with appropriate styling.
///
/// When [result] is [EvaluationIdle] and [onTap] is provided, the idle
/// display is tappable: tapping it invokes [onTap] (typically to fill the
/// input field with the example expression).
///
/// When there is a result to copy (see [primaryResultText]), long-pressing the
/// display copies it.
class ResultDisplay extends StatelessWidget {
  final EvaluationResult result;
  final VoidCallback? onTap;

  const ResultDisplay({super.key, required this.result, this.onTap});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    final (Widget child, Color borderColor) = switch (result) {
      EvaluationIdle(:final example) => (
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              'Enter an expression above.',
              style: TextStyle(
                color: colorScheme.onSurfaceVariant,
                fontSize: 16,
              ),
            ),
            if (example != null) ...[
              const SizedBox(height: 4),
              Text(
                example.outputExpression != null
                    ? 'Try: ${example.inputExpression} → ${example.outputExpression}'
                    : 'Try: ${example.inputExpression}',
                style: TextStyle(
                  color: colorScheme.onSurfaceVariant,
                  fontSize: 16,
                ),
              ),
            ],
          ],
        ),
        colorScheme.outline,
      ),
      EvaluationSuccess(:final formattedResult) => (
        Text(
          formattedResult,
          style: TextStyle(
            color: colorScheme.primary,
            fontSize: 20,
            fontWeight: FontWeight.w500,
          ),
        ),
        colorScheme.primary,
      ),
      ConversionSuccess(
        :final formattedResult,
        :final formattedReciprocal,
      ) =>
        (
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                formattedResult,
                style: TextStyle(
                  color: colorScheme.primary,
                  fontSize: 20,
                  fontWeight: FontWeight.w500,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                formattedReciprocal,
                style: TextStyle(
                  color: colorScheme.onSurfaceVariant,
                  fontSize: 16,
                ),
              ),
            ],
          ),
          colorScheme.primary,
        ),
      UnitDefinitionResult(
        :final aliasLine,
        :final definitionLine,
        :final formattedResult,
      ) =>
        (
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              if (aliasLine != null) ...[
                Text(
                  aliasLine,
                  style: TextStyle(
                    color: colorScheme.onSurfaceVariant,
                    fontSize: 14,
                  ),
                ),
                const SizedBox(height: 4),
              ],
              if (definitionLine != null) ...[
                Text(
                  definitionLine,
                  style: TextStyle(
                    color: colorScheme.onSurfaceVariant,
                    fontSize: 14,
                  ),
                ),
                const SizedBox(height: 4),
              ],
              Text(
                formattedResult,
                style: TextStyle(
                  color: colorScheme.primary,
                  fontSize: 20,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ],
          ),
          colorScheme.primary,
        ),
      FunctionDefinitionResult(:final label, :final expression) => (
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              label,
              style: TextStyle(
                color: colorScheme.onSurfaceVariant,
                fontSize: 14,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              expression ?? '<not available>',
              style: TextStyle(
                color: colorScheme.primary,
                fontSize: 18,
                fontWeight: FontWeight.w500,
              ),
            ),
          ],
        ),
        colorScheme.primary,
      ),
      FunctionConversionResult(:final functionName, :final formattedValue) => (
        Text(
          '$functionName($formattedValue)',
          style: TextStyle(
            color: colorScheme.primary,
            fontSize: 20,
            fontWeight: FontWeight.w500,
          ),
        ),
        colorScheme.primary,
      ),
      ReciprocalConversionSuccess(
        :final reciprocalInputLabel,
        :final formattedResult,
        :final formattedReciprocal,
      ) =>
        (
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              const ResultNotice('reciprocal conversion'),
              const SizedBox(height: 4),
              Text(
                reciprocalInputLabel,
                style: TextStyle(
                  color: colorScheme.primary,
                  fontSize: 16,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                formattedResult,
                style: TextStyle(
                  color: colorScheme.primary,
                  fontSize: 20,
                  fontWeight: FontWeight.w500,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                formattedReciprocal,
                style: TextStyle(
                  color: colorScheme.onSurfaceVariant,
                  fontSize: 16,
                ),
              ),
            ],
          ),
          colorScheme.primary,
        ),
      UnitListConversionResult(:final formattedResult, :final roundingNote) => (
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            if (roundingNote != null) ...[
              ResultNotice(roundingNote),
              const SizedBox(height: 4),
            ],
            Text(
              formattedResult,
              style: TextStyle(
                color: colorScheme.primary,
                fontSize: 20,
                fontWeight: FontWeight.w500,
              ),
            ),
          ],
        ),
        colorScheme.primary,
      ),
      UnitListDefinitionResult(:final label, :final definition) => (
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              label,
              style: TextStyle(
                color: colorScheme.onSurfaceVariant,
                fontSize: 14,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              definition,
              style: TextStyle(
                color: colorScheme.primary,
                fontSize: 18,
                fontWeight: FontWeight.w500,
              ),
            ),
          ],
        ),
        colorScheme.primary,
      ),
      EvaluationError(:final message) => (
        Row(
          children: [
            Icon(Icons.error_outline, color: colorScheme.error),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                message,
                style: TextStyle(color: colorScheme.error, fontSize: 16),
              ),
            ),
          ],
        ),
        colorScheme.error,
      ),
    };

    final container = Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        border: Border.all(color: borderColor),
        borderRadius: BorderRadius.circular(4),
      ),
      // The composed live-region label below carries the spoken form of the
      // whole result, so the individual text nodes are excluded to avoid
      // being read out a second time.
      child: ExcludeSemantics(child: child),
    );

    if (result is EvaluationIdle && onTap != null) {
      return Semantics(
        liveRegion: true,
        button: true,
        label: resultSpeechLabel(result),
        child: MouseRegion(
          cursor: SystemMouseCursors.click,
          child: GestureDetector(onTap: onTap, child: container),
        ),
      );
    }

    final copyText = primaryResultText(result);
    if (copyText == null) {
      return Semantics(
        liveRegion: true,
        label: resultSpeechLabel(result),
        child: container,
      );
    }
    void copy() => copyToClipboard(context, copyText);
    return Semantics(
      liveRegion: true,
      label: resultSpeechLabel(result),
      // Expose the long-press copy gesture as a discoverable action in the
      // assistive-technology actions menu.
      customSemanticsActions: {
        const CustomSemanticsAction(label: 'Copy result'): copy,
      },
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onLongPress: () {
          Feedback.forLongPress(context);
          copy();
        },
        child: container,
      ),
    );
  }
}
