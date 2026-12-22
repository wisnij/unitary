## Why

The freeform page's "Browse conformable units" modal lists units and functions, but not unit list aliases.  With `m` in the "Convert from" field, the modal does not offer `ftin` or its variants, although each is a valid conversion target.  The browser and the completion suggestions already include unit list aliases, so the modal is the one place left where they cannot be found.

## What Changes

- The conformable-units modal also lists every unit list alias that the evaluated quantity can be broken down into.  For a length, these are `ftin`, `ftin1`, `ftin2`, `ftin4`, `ftin8`, `ftin16`, `ftin32`, `ftin64`, and `inchfine`.
- Each alias is shown by its name, with its definition (such as `ft;in;1|8 in`) as the secondary text, and is sorted by name among the other entries.
- Tapping an alias fills the "Convert to" field with its name and runs the unit list conversion, as for any other entry.

## Capabilities

### New Capabilities

None.

### Modified Capabilities

- `conformable-units-query`: `UnitRepository.findConformable` also returns unit list aliases, and `ConformableEntry.definitionExpression` can hold a unit list definition.
- `conformable-units-ui`: the modal shows unit list aliases, and selecting one starts a unit list conversion.

## Impact

- `lib/core/domain/models/unit_repository.dart`: `findConformable`, the `ConformableEntry` doc comments, and the code in `buildBrowseCatalog` that finds an alias's dimension.
- No change to the modal widget's behavior in `lib/features/freeform/presentation/freeform_screen.dart`; its doc comment is updated.
- Tests for the repository and the freeform screen.
- `doc/architecture.md` and `doc/design_progress.md`.
- No new dependencies, and no change to stored data.
