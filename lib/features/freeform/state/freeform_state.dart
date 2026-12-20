import '../../../core/domain/models/quantity.dart';
import '../data/idle_examples.dart';

/// Represents the current state of freeform expression evaluation.
sealed class EvaluationResult {
  const EvaluationResult();
}

/// No input yet — show placeholder text and an optional example expression.
///
/// [example] is a randomly selected [FreeformExample] from the curated
/// example list, chosen once at app launch.  It is `null` only in tests
/// that construct the idle state directly without a selected example.
class EvaluationIdle extends EvaluationResult {
  final FreeformExample? example;

  const EvaluationIdle({this.example});
}

/// Single expression evaluated successfully.
class EvaluationSuccess extends EvaluationResult {
  final Quantity result;
  final String formattedResult;

  const EvaluationSuccess({
    required this.result,
    required this.formattedResult,
  });
}

/// Two-expression conversion succeeded.
class ConversionSuccess extends EvaluationResult {
  final double convertedValue;
  final String formattedResult;
  final String formattedReciprocal;
  final String outputUnit;

  const ConversionSuccess({
    required this.convertedValue,
    required this.formattedResult,
    required this.formattedReciprocal,
    required this.outputUnit,
  });
}

/// Bare unit, prefix+unit, or prefix name in input field — shows a
/// multi-line definition block.
///
/// [aliasLine] is pre-formatted with a leading `"= "` and shows either the
/// canonical unit ID (when the input was an alias), or the decomposed
/// `"<prefix.id> <unit.id>"` form (for prefix+unit and bare prefix aliases).
/// It is `null` when the input was already the canonical ID.
///
/// [definitionLine] is pre-formatted with a leading `"= "` and shows the
/// unit's definition expression (for derived units).  It is `null` for
/// primitive units, prefix+unit matches, and bare prefixes.
///
/// [formattedResult] is pre-formatted with a leading `"= "` and shows the
/// fully-resolved quantity using the user's current precision and notation.
class UnitDefinitionResult extends EvaluationResult {
  final String? aliasLine;
  final String? definitionLine;
  final String formattedResult;

  const UnitDefinitionResult({
    required this.aliasLine,
    required this.definitionLine,
    required this.formattedResult,
  });
}

/// Bare function name (forward or `~inverse`) in input field — shows the
/// function's definition or inverse expression.
///
/// [label] is the pre-formatted display label, e.g. `"sin(x) ="` or
/// `"~tempF(x) ="`.  [expression] is the display string for the body, or
/// `null` when no expression is available.
class FunctionDefinitionResult extends EvaluationResult {
  final String label;
  final String? expression;

  const FunctionDefinitionResult({
    required this.label,
    required this.expression,
  });
}

/// Function-name output applied via inverse — shows `functionName(value)`.
///
/// [functionName] is the name of the function whose inverse was applied
/// (e.g. `"tempC"`).  [formattedValue] is the formatted numeric result
/// (e.g. `"20"`).  The display composes these as `"tempC(20)"`.
class FunctionConversionResult extends EvaluationResult {
  final String functionName;
  final String formattedValue;

  const FunctionConversionResult({
    required this.functionName,
    required this.formattedValue,
  });
}

/// Reciprocal-dimension conversion succeeded.
///
/// [reciprocalInputLabel] is the pre-formatted reciprocal of the input
/// expression (e.g. `"1 / mph"` or `"1 / (mile/hour)"`).
/// [formattedResult] is the primary value line (e.g. `"= 2.2369363 s/m"`).
/// [formattedReciprocal] is the secondary value line
/// (e.g. `"= (1 / 0.44704) s/m"`).
/// [outputUnit] is the raw output expression string as entered by the user.
class ReciprocalConversionSuccess extends EvaluationResult {
  final String reciprocalInputLabel;
  final String formattedResult;
  final String formattedReciprocal;
  final String outputUnit;

  const ReciprocalConversionSuccess({
    required this.reciprocalInputLabel,
    required this.formattedResult,
    required this.formattedReciprocal,
    required this.outputUnit,
  });
}

/// Conversion to a unit list succeeded.
///
/// [formattedResult] is the sum of parts, pre-formatted with a leading
/// `"= "` (e.g. `"= 3 ft + 3 in + 2|8in"`).  [roundingNote] is the note
/// shown when a remainder was discarded (e.g.
/// `"rounded down to nearest 1|8in"`), or `null` otherwise.
class UnitListConversionResult extends EvaluationResult {
  final String formattedResult;
  final String? roundingNote;

  const UnitListConversionResult({
    required this.formattedResult,
    this.roundingNote,
  });
}

/// Bare unit list alias name in input field — shows the alias's definition.
///
/// [label] is the pre-formatted display label (e.g. `"ftin ="`), and
/// [definition] the alias's definition text (e.g. `"ft;in;1|8 in"`).  Kept
/// separate from [FunctionDefinitionResult], although it renders the same
/// way, because a unit list is not a function.
class UnitListDefinitionResult extends EvaluationResult {
  final String label;
  final String definition;

  const UnitListDefinitionResult({
    required this.label,
    required this.definition,
  });
}

/// Evaluation failed with an error message.
class EvaluationError extends EvaluationResult {
  final String message;

  const EvaluationError({required this.message});
}

/// Returns `true` when [result] carries a well-defined quantity that supports
/// browsing conformable units.
///
/// Uses an exhaustive switch so that any future [EvaluationResult] subtype
/// that is not explicitly handled will produce a compile error.
bool conformableBrowseEnabled(EvaluationResult result) {
  return switch (result) {
    EvaluationSuccess() => true,
    ConversionSuccess() => true,
    UnitDefinitionResult() => true,
    FunctionConversionResult() => true,
    ReciprocalConversionSuccess() => true,
    UnitListConversionResult() => true,
    EvaluationIdle() => false,
    EvaluationError() => false,
    FunctionDefinitionResult() => false,
    UnitListDefinitionResult() => false,
  };
}
