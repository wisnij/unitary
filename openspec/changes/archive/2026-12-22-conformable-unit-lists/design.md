## Context

`UnitRepository.findConformable(Dimension target)` builds the entries for the conformable-units modal.  It goes through `_units` and `_functions`, but not `_unitLists`, the separate namespace where the 15 unit list aliases are registered.

`buildBrowseCatalog` already finds a dimension for each alias: it evaluates the alias's first member, and treats a failure as "no dimension".  A test sweep over the predefined aliases checks that every member is conformable with the first, so the first member's dimension stands for the whole list.

The modal shows an entry's `functionLabel`, else its `definitionExpression`, else `[primitive unit]`.  Tapping an entry puts its `name` in the "Convert to" field and evaluates.

## Goals / Non-Goals

**Goals:**

- `findConformable` returns the unit list aliases that match the target dimension.
- The modal, the browser, and the detail page describe an alias in the same way.

**Non-Goals:**

- Enabling the button when the "Convert from" field holds a bare alias name such as `ftin`.  An alias has no quantity, and the button stays disabled for it.
- Looser matching for dimensionless units such as `radian`.  See the third decision.
- Grouping, filtering, or searching in the modal.

## Decisions

### Put the alias's definition in `definitionExpression`

An alias's entry has `name` set to the alias ID and `definitionExpression` set to the alias's `definition` text.  `functionLabel` and `aliasFor` are null.  The modal then shows the definition as secondary text with no widget change, which matches the browser's summary line for the same alias.

Alternatives considered:

- A new `unitListDefinition` field or an entry kind.  Nothing would use the distinction, because the modal treats the entry like any other.
- A bracketed label such as `[unit list]`.  It would hide the definition, which is the only thing that tells `ftin2` from `ftin16`.
- Setting `aliasFor` to the definition, giving the title `ftin = ft;in;1|8 in`.  `aliasFor` holds the primary ID of a registered unit or function, and a definition is not one.

### Share the dimension lookup with `buildBrowseCatalog`

The code that evaluates an alias's first member moves to a private helper that returns `Dimension?`, and both methods call it.  This keeps the browser's grouping and the modal's contents in agreement.  An alias whose first member cannot be evaluated is left out of the results, like a unit that cannot be resolved.

The result is not cached.  Each call parses at most 15 short expressions, and the units they name come from the resolution cache.

### Match on exact dimension equality

Aliases use the same `==` test as units and functions.  The conversion itself is more permissive, since it ignores dimensionless units: `1` converts to `dms`, but `dms` (dimension `radian`) is not listed for the input `1`.  The modal already leaves out `degree` for that input, so an exception for aliases alone would be inconsistent.

## Risks / Trade-offs

- [The length list gets nine more entries, eight of them starting with `ftin`] → They sort together, and the list already holds several hundred entries.
- [A future user-defined alias could have members that do not match each other] → Out of scope here.  Validation belongs with the feature that creates such aliases, and the conversion already reports the mismatch.
