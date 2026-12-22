## 1. Query

- [x] 1.1 Write tests in the `UnitRepository.findConformable` group of `test/core/domain/models/unit_repository_test.dart`: a matching alias is included with its definition in `definitionExpression` and null `functionLabel` and `aliasFor`; an alias with a different dimension is excluded; an alias whose first member cannot be evaluated is excluded without an exception; aliases are sorted among the other entries
- [x] 1.2 Write tests against `UnitRepository.withPredefinedUnits()`: the length dimension returns exactly the aliases `ftin`, `ftin1`, `ftin2`, `ftin4`, `ftin8`, `ftin16`, `ftin32`, `ftin64`, and `inchfine`; the time dimension returns exactly `hms` and `time`
- [x] 1.3 Move the code in `buildBrowseCatalog` that finds an alias's dimension into a private helper, and check that the existing browse catalog tests still pass
- [x] 1.4 Add unit list aliases to `findConformable`, and update its doc comment and those of `ConformableEntry`

## 2. Modal

- [x] 2.1 Write widget tests in `test/features/freeform/presentation/freeform_screen_test.dart`: with `m` as the input, the modal lists `ftin` with the secondary text `ft;in;1|8 in` (scroll the list to reach it); tapping it closes the modal, puts `ftin` in the "Convert to" field, and shows the unit list result
- [x] 2.2 Update the doc comment of `_ConformableUnitsModal` to mention unit list aliases

## 3. Documentation and verification

- [x] 3.1 Update the unit lists section of `doc/architecture.md` to mention the conformable-units modal, and add an entry to `doc/design_progress.md`
- [x] 3.2 Run `flutter test --reporter failures-only` and `flutter analyze`
