import '../../../core/domain/errors.dart';
import '../../../core/domain/models/quantity.dart';
import '../../../core/domain/models/unit_list.dart';
import '../../../core/domain/models/unit_repository.dart' show UnitMatch;
import '../../../core/domain/parser/ast.dart';
import '../../../core/domain/parser/expression_parser.dart';
import '../../../core/domain/services/unit_list_breakdown.dart';
import '../../../shared/utils/quantity_formatter.dart';
import '../../settings/models/user_settings.dart';
import '../models/worksheet.dart';

/// A single cell result from [computeWorksheet].
///
/// [text] is the string to display in the row's input field.
/// [isError] is true when [text] is an error label rather than a numeric value.
class WorksheetCellResult {
  final String text;
  final bool isError;

  const WorksheetCellResult({required this.text, required this.isError});

  /// Convenience constructor for a normal numeric value.
  const WorksheetCellResult.value(this.text) : isError = false;

  /// Convenience constructor for an error label.
  const WorksheetCellResult.error(this.text) : isError = true;

  @override
  bool operator ==(Object other) =>
      other is WorksheetCellResult &&
      other.text == text &&
      other.isError == isError;

  @override
  int get hashCode => Object.hash(text, isError);

  @override
  String toString() => 'WorksheetCellResult(text: $text, isError: $isError)';
}

/// Computes display values for all rows in a worksheet given a typed source value.
///
/// Returns a [WorksheetResult] with one entry per row.  The source row entry
/// is always `null` (the provider preserves the user's raw text there).
/// If the source text is not a valid value for its row, or the base quantity
/// cannot be computed, all entries are `null` (clear the row).
///
/// For a [UnitListRow], [sourceText] and the returned text are the row's
/// segment texts joined with `;`.
WorksheetResult computeWorksheet({
  required List<WorksheetRow> rows,
  required int sourceIndex,
  required String sourceText,
  required ExpressionParser parser,
  required UserSettings settings,
}) {
  final cleared = WorksheetResult(List.filled(rows.length, null));
  final Quantity? base;
  try {
    base = _computeBase(parser, rows[sourceIndex], sourceText);
  } on UnitaryException {
    return cleared;
  }
  if (base == null) {
    return cleared;
  }

  final values = List<WorksheetCellResult?>.filled(rows.length, null);
  for (var i = 0; i < rows.length; i++) {
    if (i == sourceIndex) {
      continue; // provider preserves raw text
    }
    values[i] = _computeTargetResult(parser, rows[i], base, settings);
  }
  return WorksheetResult(values);
}

/// Returns the member texts of a [UnitListRow]'s [expression], or `null` if
/// the expression is not a unit list without a terminator.
///
/// The expression may be a written-out list (`"ft;in"`) or a unit list alias
/// (`"hms"`).  Member texts keep their spacing (`"1|8 in"`).
List<String>? unitListMemberTexts(ExpressionParser parser, String expression) {
  try {
    return [for (final m in _plainUnitList(parser, expression).members) m.text];
  } on UnitaryException {
    return null;
  }
}

/// Returns a name for each member of a [UnitListRow]'s [expression], for a
/// screen reader to speak, or `null` if the expression is not a unit list
/// without a terminator.
///
/// A member that is a single unit, possibly with a prefix, is named by the
/// unit's main name in the unit database (`ft` → `foot`, `kft` →
/// `kilofoot`), since a speech engine reads abbreviations and symbols badly.
/// Any other member (`1|8 in`) keeps its text.
List<String>? unitListMemberNames(ExpressionParser parser, String expression) {
  final texts = unitListMemberTexts(parser, expression);
  if (texts == null) {
    return null;
  }
  return [
    for (final text in texts)
      switch (parser.repo.findUnitWithPrefix(text)) {
        UnitMatch(:final unit?, :final prefix) =>
          '${prefix?.id ?? ''}${unit.id}',
        _ => text,
      },
  ];
}

/// The result of [computeWorksheet]: one nullable [WorksheetCellResult] per row.
///
/// A `null` entry means "preserve / clear" — either it is the source row
/// (index left intentionally null) or input was invalid.
class WorksheetResult {
  final List<WorksheetCellResult?> values;
  const WorksheetResult(this.values);
}

/// Computes the base [Quantity] from the source row's typed text, or returns
/// `null` if the text is not a valid value for the row.
Quantity? _computeBase(ExpressionParser parser, WorksheetRow row, String text) {
  return switch (row.kind) {
    UnitRow() => _withNumber(
      text,
      (value) => _unitRowBase(parser, row.expression, value),
    ),
    FunctionRow() => _withNumber(
      text,
      (value) => _funcRowBase(parser, row.expression, value),
    ),
    UnitListRow() => _unitListRowBase(parser, row.expression, text),
  };
}

/// Parses [text] as a number and passes it to [compute], or returns `null`
/// if [text] is empty or not a number.
Quantity? _withNumber(String text, Quantity Function(double) compute) {
  final value = text.trim().isEmpty ? null : double.tryParse(text);
  return value == null ? null : compute(value);
}

/// For a [UnitRow] source: `base = value × unitQty`.
Quantity _unitRowBase(
  ExpressionParser parser,
  String expression,
  double value,
) {
  final unitQty = parser.evaluate(expression);
  return Quantity(value * unitQty.value, unitQty.dimension);
}

/// For a [FunctionRow] source: `base = func.call([dimensionless(value)])`.
Quantity _funcRowBase(
  ExpressionParser parser,
  String functionName,
  double value,
) {
  final func = parser.repo.findFunction(functionName);
  if (func == null) {
    throw EvalException('Unknown function: "$functionName"');
  }
  final context = EvalContext(repo: parser.repo, visited: parser.visited);
  return func.call([Quantity.dimensionless(value)], context);
}

/// For a [UnitListRow] source: `base = Σ segment_i × member_i`.
///
/// [text] holds one segment per member, joined with `;`.  An empty segment
/// counts as 0.  Returns `null` if the segment count is wrong, every segment
/// is empty, or a segment is not a number.  Throws a [DimensionException] if
/// a member is not conformable with the first.
Quantity? _unitListRowBase(
  ExpressionParser parser,
  String expression,
  String text,
) {
  final members = _unitListMembers(parser, expression);
  final segments = text.split(';');
  if (segments.length != members.length ||
      segments.every((s) => s.trim().isEmpty)) {
    return null;
  }

  final first = members.first;
  var total = 0.0;
  for (var i = 0; i < members.length; i++) {
    final member = members[i];
    if (!member.value.isConformableWith(first.value)) {
      throw DimensionException(
        'Unit list member "${member.text}" is not conformable with the '
        'first member "${first.text}"',
      );
    }
    final segment = segments[i];
    if (segment.trim().isEmpty) {
      continue;
    }
    final value = double.tryParse(segment);
    if (value == null) {
      return null;
    }
    total += value * member.value.value;
  }
  return Quantity(total, first.value.dimension);
}

/// Parses [expression] as a unit list without a terminator, or throws an
/// [EvalException].
UnitListNode _plainUnitList(ExpressionParser parser, String expression) {
  final node = parser.parseQuery(expression);
  if (node is! UnitListNode || node.mode != UnitListMode.plain) {
    throw EvalException(
      'Not a unit list without a terminator: "$expression"',
    );
  }
  return node;
}

/// Parses [expression] as a unit list without a terminator and evaluates its
/// members.
List<UnitListMemberValue> _unitListMembers(
  ExpressionParser parser,
  String expression,
) {
  return [
    for (final member in _plainUnitList(parser, expression).members)
      (text: member.text, value: parser.evaluateNode(member.expression)),
  ];
}

/// Computes the [WorksheetCellResult] for a target row from a base [Quantity].
///
/// Returns an error result with a specific label on failure:
/// - `"wrong unit type"` — dimension mismatch
/// - `"out of bounds"` — value outside the function's domain
/// - `"no inverse"` — target [FunctionRow] has no inverse
/// - `"error"` — unexpected failure
WorksheetCellResult _computeTargetResult(
  ExpressionParser parser,
  WorksheetRow row,
  Quantity base,
  UserSettings settings,
) {
  try {
    final text = switch (row.kind) {
      UnitRow() => _formatTarget(
        _unitRowTarget(parser, row.expression, base),
        settings,
      ),
      FunctionRow() => _formatTarget(
        _funcRowTarget(parser, row.expression, base),
        settings,
      ),
      UnitListRow() => _unitListRowTarget(
        parser,
        row.expression,
        base,
        settings,
      ),
    };
    return WorksheetCellResult.value(text);
  } on DimensionException {
    return const WorksheetCellResult.error('wrong unit type');
  } on BoundsException {
    return const WorksheetCellResult.error('out of bounds');
  } on _NoInverseException {
    return const WorksheetCellResult.error('no inverse');
  } catch (_) {
    return const WorksheetCellResult.error('error');
  }
}

/// Formats a target row's numeric display value.
String _formatTarget(double value, UserSettings settings) => formatValue(
  value,
  precision: settings.precision,
  notation: settings.notation,
);

/// For a [UnitListRow] target: the plain-mode breakdown of [base] over the
/// row's members, one count per member joined with `;`.
///
/// A member with no part in the breakdown shows `0`.  When the breakdown is
/// negative, every non-zero count carries the sign, so that adding up the
/// segments as a source gives [base] back.
String _unitListRowTarget(
  ExpressionParser parser,
  String expression,
  Quantity base,
  UserSettings settings,
) {
  final members = _unitListMembers(parser, expression);
  final breakdown = breakDownUnitList(
    input: base,
    members: members,
    mode: UnitListMode.plain,
    precision: settings.precision,
    dimensionlessIds: parser.repo.dimensionlessIds,
  );
  final counts = List<double>.filled(members.length, 0);
  for (final part in breakdown.parts) {
    counts[part.memberIndex] = part.count;
  }
  return [
    for (final count in counts)
      count == 0
          ? '0'
          : _formatTarget(breakdown.negative ? -count : count, settings),
  ].join(';');
}

/// For a [UnitRow] target: `display = base.value / unitQty.value`.
double _unitRowTarget(
  ExpressionParser parser,
  String expression,
  Quantity base,
) {
  final unitQty = parser.evaluate(expression);
  if (!base.isConformableWith(unitQty)) {
    throw DimensionException(
      'Cannot convert ${base.dimension.canonicalRepresentation()} '
      'to ${unitQty.dimension.canonicalRepresentation()}',
    );
  }
  return base.value / unitQty.value;
}

/// For a [FunctionRow] target: `display = func.callInverse([base]).value`.
///
/// Returns the display value, or throws a named error:
/// - returns `"no inverse"` error result inline (no exception) when inverse is absent
double _funcRowTarget(
  ExpressionParser parser,
  String functionName,
  Quantity base,
) {
  final func = parser.repo.findFunction(functionName);
  if (func == null) {
    throw EvalException('Unknown function: "$functionName"');
  }
  if (!func.hasInverse) {
    // Rethrow as a sentinel recognised by _computeTargetResult.
    throw _NoInverseException(functionName);
  }
  final context = EvalContext(repo: parser.repo, visited: parser.visited);
  final result = func.callInverse([base], context);
  return result.value;
}

/// Internal sentinel used to surface "no inverse" without exposing it as a
/// public API.  Caught exclusively in [_computeTargetResult].
class _NoInverseException implements Exception {
  final String functionName;
  const _NoInverseException(this.functionName);
}
