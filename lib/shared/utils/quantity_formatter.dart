import 'dart:math' as math;

import '../../core/domain/models/quantity.dart';
import '../../core/domain/services/unit_list_breakdown.dart';
import '../../core/domain/utils.dart';
import '../../features/settings/models/user_settings.dart';

/// Formats a [Quantity] as a string with value and unit label.
///
/// Dimensionless quantities show only the value. Dimensioned quantities
/// append the unit label, which is [dimension] if provided, or
/// [Quantity.dimension]'s canonical representation otherwise.
///
/// If the effective dimension string starts with `"1 /"` (i.e., a purely
/// reciprocal dimension), the leading `"1 "` is stripped so that, for example,
/// a quantity of 2 with dimension `1/m` renders as `"2 / m"` rather than
/// `"2 1 / m"`.
String formatQuantity(
  Quantity quantity, {
  required int precision,
  Notation notation = Notation.automatic,
  String? dimension,
}) {
  final valueStr = formatValue(
    quantity.value,
    precision: precision,
    notation: notation,
  );
  final effectiveDimension =
      dimension ?? quantity.dimension.canonicalRepresentation();
  if (effectiveDimension == '1') {
    return valueStr;
  }
  final displayDimension = effectiveDimension.startsWith('1 /')
      ? effectiveDimension.substring(2)
      : effectiveDimension;
  return '$valueStr $displayDimension';
}

/// Formats a numeric [value] as a string according to [notation] and
/// [precision].
String formatValue(
  double value, {
  required int precision,
  Notation notation = Notation.automatic,
}) {
  if (value == 0) {
    return '0';
  }
  if (value.isInfinite) {
    return value.isNegative ? '-Infinity' : 'Infinity';
  }

  return switch (notation) {
    Notation.automatic => _formatAutomatic(value, precision),
    Notation.scientific => _formatScientific(value, precision),
    Notation.engineering => _formatEngineering(value, precision),
  };
}

String _formatAutomatic(double value, int precision) =>
    stripTrailingZeros(value.toStringAsPrecision(precision));

/// Computes floor(log10(absValue)) robustly by cross-checking the
/// floating-point log against a power-of-10 round-trip.
int _log10Floor(double absVal) {
  var exp = (math.log(absVal) / math.ln10).floor();
  // Correct for floating-point imprecision: if 10^(exp+1) <= absVal,
  // then exp was too low.
  if (math.pow(10.0, exp + 1) <= absVal) {
    exp++;
  }
  // If 10^exp > absVal, exp was too high.
  if (math.pow(10.0, exp) > absVal) {
    exp--;
  }
  return exp;
}

String _formatScientific(double value, int precision) {
  final negative = value < 0;
  final absVal = value.abs();
  final exponent = _log10Floor(absVal);
  final mantissa = absVal / math.pow(10.0, exponent);

  final mantissaStr = mantissa.toStringAsFixed(precision);
  final sign = negative ? '-' : '';
  final expSign = exponent >= 0 ? '+' : '';
  return '$sign${mantissaStr}e$expSign$exponent';
}

String _formatEngineering(double value, int precision) {
  final negative = value < 0;
  final absVal = value.abs();
  final rawExponent = _log10Floor(absVal);
  // Round exponent down to nearest multiple of 3.
  // Use floorDiv to handle negative exponents correctly.
  final exponent = _floorDiv(rawExponent, 3) * 3;
  final mantissa = absVal / math.pow(10.0, exponent);

  final mantissaStr = mantissa.toStringAsFixed(precision);
  final sign = negative ? '-' : '';
  final expSign = exponent >= 0 ? '+' : '';
  return '$sign${mantissaStr}e$expSign$exponent';
}

/// Formats an output unit string for display after a numeric value.
///
/// Rules applied in order:
/// 1. If [unit] contains `+` or `-`, it is wrapped in parentheses to avoid
///    ambiguity with the preceding numeric result.
/// 2. Else if [unit] starts with a digit (`0`–`9`) or `.`, it is prefixed
///    with `× ` (U+00D7) so it does not visually run together with the number.
/// 3. Otherwise, [unit] is returned unchanged.
String formatOutputUnit(String unit) {
  if (unit.contains('+') || unit.contains('-')) {
    return '($unit)';
  }
  if (unit.startsWith(RegExp('[0-9.]'))) {
    return '× $unit';
  }
  return unit;
}

/// Matches a letter, digit, or whitespace character in any script.
final _wordCharacterPattern = RegExp(r'[\p{L}\p{N}\s]', unicode: true);

/// Whether [unit] is a symbol unit, written with no letters, digits, or
/// whitespace (such as `°`, `′`, and `″`).
///
/// A count is written directly against a symbol unit (`45°`) and separated
/// from any other unit by a space (`3 ft`).
bool isSymbolUnit(String unit) =>
    unit.isNotEmpty && !_wordCharacterPattern.hasMatch(unit);

/// Writes a formatted [count] followed by [unit], passed through
/// [formatOutputUnit]: `3 ft`, `2 × 1|8 in`, or `45°` for a symbol unit
/// (see [isSymbolUnit]).
String formatCountWithUnit(String count, String unit) =>
    isSymbolUnit(unit) ? '$count$unit' : '$count ${formatOutputUnit(unit)}';

/// Matches a unit list member written as `1|d ...`, capturing the
/// denominator `d`.
final _unitFractionPattern = RegExp(
  r'^1\|([0-9]*\.?[0-9]+(?:[eE][-+]?[0-9]+)?)',
);

/// Matches the operators that keep a `1|d ...` member from being folded:
/// `+` and `-`, which [formatOutputUnit] parenthesizes, and `^` and `**`,
/// which bind more loosely than `|`.
final _unfoldablePattern = RegExp(r'[-+^]|\*\*');

/// Formats a unit list [breakdown] as a single result string, such as
/// `= 3 ft + 3 in + 2|8in`.
///
/// [memberTexts] are the list's member texts, indexed by
/// [UnitListPart.memberIndex].  Counts are formatted with [formatValue].  A
/// whole count `k` on a member written `1|d ...` with `0 < k < d` is folded
/// into the fraction (`2|8in`), so the result never shows an improper
/// fraction.  A member containing `+`, `-`, `^`, or `**` is never folded,
/// since the fold would change its value: `3|8 in + 1 mm` multiplies only
/// the first term, and `2|8^2 in` raises the new fraction to the power.
/// Every other count is followed by the member passed through
/// [formatOutputUnit] (`3 ft`, `2.9606299 × 1|8in`, `0 × 1|8in`,
/// `3 (1|8 in + 1 mm)`), with no space before a symbol unit (`45°`; see
/// [isSymbolUnit]).  Parts are joined with
/// ` + `, or with a leading `-` and ` - ` when the breakdown is negative.
String formatUnitListResult(
  UnitListBreakdown breakdown,
  List<String> memberTexts, {
  required int precision,
  Notation notation = Notation.automatic,
}) {
  final parts = [
    for (final part in breakdown.parts)
      _formatUnitListPart(
        part,
        memberTexts[part.memberIndex],
        precision: precision,
        notation: notation,
      ),
  ];
  final sign = breakdown.negative ? '-' : '';
  final separator = breakdown.negative ? ' - ' : ' + ';
  return '= $sign${parts.join(separator)}';
}

String _formatUnitListPart(
  UnitListPart part,
  String member, {
  required int precision,
  required Notation notation,
}) {
  if (part.isWhole) {
    final match = _unitFractionPattern.firstMatch(member);
    final denominator = match == null ? null : double.parse(match[1]!);
    if (denominator != null &&
        part.count >= 1 &&
        part.count < denominator &&
        !_unfoldablePattern.hasMatch(member)) {
      return '${part.count.toInt()}${member.substring(1)}';
    }
  }
  final count = formatValue(
    part.count,
    precision: precision,
    notation: notation,
  );
  return formatCountWithUnit(count, member);
}

/// The note shown with a unit list result whose remainder was discarded.
String formatUnitListRoundingNote(String lastMemberText) =>
    'rounded down to nearest $lastMemberText';

/// Matches the signed exponent suffix emitted by the value formatters (and by
/// `toStringAsPrecision`): a digit, `e`, an explicit sign, and digits.  The
/// leading digit is captured so it can be preserved in the replacement.
final _speechExponentPattern = RegExp(r'(\d)e([+-])(\d+)');

/// Spoken replacements for structural symbols in formatted result strings.
///
/// Each symbol is replaced with its word padded by spaces (so forms without
/// surrounding whitespace, like `km/hr` or `s^2`, remain word-separated);
/// runs of spaces are collapsed afterwards.  Only a `-` with a space on both
/// sides is worded: a sign attached to a number (`-3`) is read by screen
/// readers as part of the number.
const _speechSymbolWords = <String, String>{
  '=': 'equals',
  '/': 'per',
  '^': 'to the power',
  '×': 'times',
  '*': 'times',
  '|': 'over',
  '+': 'plus',
  ' - ': 'minus',
  ';': 'semicolon',
};

/// Rewrites a formatted display string into a speech-friendly form for
/// screen-reader announcement.
///
/// Structural symbols are worded (`=` "equals", `/` "per", `^` "to the power",
/// `×`/`*` "times", `|` "over", `+` "plus", a `-` with a space on both sides
/// "minus", and the unit list separator `;` "semicolon") and signed exponent
/// suffixes such as `1.5e+3` are spoken as "1.5 times 10 to the 3" (negative
/// exponents as "times 10 to the negative N").  The exponent rewrite runs
/// first, so an exponent's sign is never worded as "plus" or "minus".  Unit
/// names and all other content are left unchanged; an unsigned form like `2e3`
/// (never emitted by the value formatters) is not treated as an exponent.
String formatSpeech(String formatted) {
  var result = formatted.replaceAllMapped(_speechExponentPattern, (m) {
    final negative = m[2] == '-';
    return '${m[1]} times 10 to the ${negative ? 'negative ' : ''}${m[3]}';
  });
  _speechSymbolWords.forEach((symbol, word) {
    result = result.replaceAll(symbol, ' $word ');
  });
  return result.replaceAll(RegExp(' {2,}'), ' ').trim();
}

/// Floor division that works correctly for negative numbers.
int _floorDiv(int a, int b) {
  final result = a ~/ b;
  // Dart's ~/ truncates toward zero; adjust for negative results.
  if ((a ^ b) < 0 && result * b != a) {
    return result - 1;
  }
  return result;
}
