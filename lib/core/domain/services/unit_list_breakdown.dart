import 'dart:math' as math;

import '../errors.dart';
import '../models/quantity.dart';
import '../models/unit_list.dart';

/// One member of a unit list being broken down: its source [text], used in
/// error messages, and its evaluated [value].
typedef UnitListMemberValue = ({String text, Quantity value});

/// One part of a unit list breakdown: a [count] of the member at
/// [memberIndex].
class UnitListPart {
  /// Index of the member in the unit list.  In repeat-last mode the last
  /// member can appear twice: once whole and once fractional.
  final int memberIndex;

  /// The count of the member.  The input's sign is in
  /// [UnitListBreakdown.negative], so the count is negative only when the
  /// member's value is negative.
  final double count;

  /// Whether [count] is a whole number.
  final bool isWhole;

  const UnitListPart(this.memberIndex, this.count, {required this.isWhole});

  @override
  String toString() =>
      'UnitListPart($memberIndex, $count${isWhole ? ', whole' : ''})';
}

/// The result of breaking a quantity down over a unit list.
class UnitListBreakdown {
  /// Whether the input was negative.  The sign applies to every part.
  final bool negative;

  /// Whether a remainder was discarded (round-down mode only).  This is true
  /// also when every count is zero, because then the whole input was
  /// discarded.
  final bool rounded;

  /// The non-zero parts, in member order.  When every count is zero this is
  /// a single whole zero part on the last member.
  final List<UnitListPart> parts;

  const UnitListBreakdown({
    required this.negative,
    required this.rounded,
    required this.parts,
  });
}

/// Breaks [input] down into whole-number counts of each of [members], from
/// first to last, as GNU Units does for a unit list such as `ft;in;1|8 in`.
///
/// Every member must be conformable with the first member, and the input
/// with the first member, ignoring the unit IDs in [dimensionlessIds]; each
/// failure throws a [DimensionException] with its own message.  A member
/// whose value is zero throws `EvalException('Division by zero')`.
///
/// The [mode] decides what happens after the last member:
///
/// * [UnitListMode.plain]: the last member takes the whole remainder as a
///   fractional count.
/// * [UnitListMode.repeatLast]: as plain, with the last member repeated, so
///   it gets a whole count and then the fractional remainder.
/// * [UnitListMode.roundDown]: every member takes a whole count and the
///   remainder is discarded, rounding toward zero.
///
/// The algorithm works on the absolute value of the input and reports the
/// sign separately.  Whole counts are rounded toward zero, so a member with
/// a negative value gets a negative count and the remainder keeps its sign,
/// as in GNU Units: `1 m` over `-1 ft;in` is `-3 (-1 ft) + 3.3700787 in`.
/// Zero counts are left out wherever they fall; if every count is zero, the
/// result is a single zero on the last member.
///
/// **The zero tolerance is relative to the whole input.**  A count within
/// `T = |input| × 10^(−precision)` (in base units) of a whole number snaps
/// to it, and a remainder no larger than `T` counts as zero and ends the
/// breakdown.  This hides remainders that are too small to show at the
/// current [precision] setting, such as floating-point error: `1 ft` over
/// `in;1|8 in` is `12 in`, not `12 in + 1.4e-15 × 1|8 in`.  The tolerance is
/// measured against the input rather than against each part's own display,
/// because a per-part rule loses visible remainders at low precision: at
/// precision 2, the first count of `12.4 ft` over `ft;in` displays as `12`,
/// and treating it as whole would discard 4.8 in.
///
/// The fractional count on the last member is not snapped with `T`, which
/// could round it by more than its own display shows (`4.8 in` to `5 in` in
/// the example above).  It is marked whole only when it would display as a
/// whole number at [precision].
UnitListBreakdown breakDownUnitList({
  required Quantity input,
  required List<UnitListMemberValue> members,
  required UnitListMode mode,
  required int precision,
  Set<String> dimensionlessIds = const {},
}) {
  if (members.isEmpty) {
    throw ArgumentError.value(members, 'members', 'must not be empty');
  }
  _checkConformable(input, members, dimensionlessIds);

  final lastIndex = members.length - 1;
  final order = [
    for (var i = 0; i < members.length; i++) i,
    if (mode == UnitListMode.repeatLast) lastIndex,
  ];

  final negative = input.value < 0;
  final magnitude = input.value.abs();
  final tolerance = magnitude * math.pow(10.0, -precision);

  final parts = <UnitListPart>[];
  var remainder = magnitude;
  for (var step = 0; step < order.length; step++) {
    final memberIndex = order[step];
    final unitValue = members[memberIndex].value.value;
    if (unitValue == 0.0) {
      throw EvalException('Division by zero');
    }
    final count = remainder / unitValue;
    final nearest = count.roundToDouble();

    final isFinal = step == order.length - 1;
    if (isFinal && mode != UnitListMode.roundDown) {
      if (remainder > tolerance) {
        final displaysWhole =
            (count - nearest).abs() <= count.abs() * math.pow(10.0, -precision);
        parts.add(
          displaysWhole
              ? UnitListPart(memberIndex, nearest, isWhole: true)
              : UnitListPart(memberIndex, count, isWhole: false),
        );
      }
      remainder = 0;
      break;
    }

    final whole = (count - nearest).abs() * unitValue.abs() <= tolerance
        ? nearest
        : count.truncateToDouble();
    if (whole != 0) {
      parts.add(UnitListPart(memberIndex, whole, isWhole: true));
    }
    remainder = math.max(0, remainder - whole * unitValue);
    if (remainder <= tolerance) {
      remainder = 0;
      break;
    }
  }

  if (parts.isEmpty) {
    return UnitListBreakdown(
      negative: false,
      rounded: mode == UnitListMode.roundDown && remainder > 0,
      parts: [UnitListPart(lastIndex, 0, isWhole: true)],
    );
  }
  return UnitListBreakdown(
    negative: negative,
    rounded: mode == UnitListMode.roundDown && remainder > 0,
    parts: parts,
  );
}

/// Checks every member against the first, then the input against the first,
/// as GNU Units does.
void _checkConformable(
  Quantity input,
  List<UnitListMemberValue> members,
  Set<String> dimensionlessIds,
) {
  final first = members.first;
  for (final member in members.skip(1)) {
    if (!member.value.dimension.isConformableIgnoring(
      first.value.dimension,
      dimensionlessIds,
    )) {
      throw DimensionException(
        'Unit list member "${member.text}" is not conformable with the '
        'first member "${first.text}"',
      );
    }
  }
  if (!input.dimension.isConformableIgnoring(
    first.value.dimension,
    dimensionlessIds,
  )) {
    throw DimensionException(
      'Cannot convert ${input.dimension.canonicalRepresentation()} '
      'to ${first.value.dimension.canonicalRepresentation()}',
    );
  }
}
