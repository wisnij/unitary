/// How a unit list treats the value left after its last member.
enum UnitListMode {
  /// No terminator (`ft;in`): the last member takes the whole remainder as a
  /// fractional count.
  plain,

  /// A trailing `;` (`ft;in;`): the last member is repeated, so its
  /// whole-number count and its fractional remainder are shown separately.
  repeatLast,

  /// A trailing `;;` (`ft;in;;`): every member takes a whole-number count and
  /// the remainder is discarded, rounding toward zero.
  roundDown,
}

/// A named unit list, such as `ftin` for `ft;in;1|8 in`.
///
/// Imported from GNU Units `!unitlist` definitions.  A unit list alias can
/// only be used alone as a conversion target, optionally followed by a `;`
/// or `;;` terminator.  Its members are kept as source text and parsed when
/// the alias is used.
class UnitListAlias {
  /// The alias name.
  final String id;

  /// The definition's source text, for display (e.g. `ft;in;1|8 in`).
  final String definition;

  /// The member expressions' source texts, trimmed, in order.
  final List<String> members;

  /// An optional human-readable description.
  final String? description;

  const UnitListAlias({
    required this.id,
    required this.definition,
    required this.members,
    this.description,
  });

  /// Creates an alias whose members are the `;`-separated parts of
  /// [definition], with surrounding whitespace trimmed.
  factory UnitListAlias.fromDefinition(
    String id,
    String definition, {
    String? description,
  }) => UnitListAlias(
    id: id,
    definition: definition,
    members: [for (final m in definition.split(';')) m.trim()],
    description: description,
  );
}
