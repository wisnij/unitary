import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:unitary/core/domain/models/unit.dart';
import 'package:unitary/core/domain/models/unit_repository.dart';
import 'package:unitary/core/domain/models/unit_repository_provider.dart';
import 'package:unitary/features/worksheet/data/predefined_worksheets.dart';
import 'package:unitary/features/worksheet/data/worksheet_repository.dart';
import 'package:unitary/features/worksheet/state/worksheet_provider.dart';
import 'package:unitary/features/worksheet/state/worksheet_state.dart';

import '../../../helpers/repository_overrides.dart';

void main() {
  late TestRepositories repos;
  late ProviderContainer container;

  setUp(() async {
    repos = await TestRepositories.create();
    container = ProviderContainer(overrides: repos.overrides);
  });

  tearDown(() {
    container.dispose();
  });

  group('WorksheetNotifier', () {
    test('initial state has no active worksheet and no active row', () {
      final state = container.read(worksheetProvider);
      expect(state.worksheetId, isNull);
      expect(state.activeRowIndex, isNull);
    });

    test('selectWorksheet changes the active template', () {
      container.read(worksheetProvider.notifier).selectWorksheet('mass');
      expect(container.read(worksheetProvider).worksheetId, 'mass');
    });

    test('selectWorksheet from no selection sets the active template', () {
      expect(container.read(worksheetProvider).worksheetId, isNull);
      container.read(worksheetProvider.notifier).selectWorksheet('length');
      expect(container.read(worksheetProvider).worksheetId, 'length');
    });

    test('selectWorksheet with same id is a no-op', () {
      container.read(worksheetProvider.notifier).selectWorksheet('mass');
      container.read(worksheetProvider.notifier).selectWorksheet('mass');
      expect(container.read(worksheetProvider).worksheetId, 'mass');
    });

    test('selectWorksheet clears activeRowIndex', () {
      container.read(worksheetProvider.notifier).onRowChanged('length', 0, '1');
      expect(container.read(worksheetProvider).activeRowIndex, 0);
      container.read(worksheetProvider.notifier).selectWorksheet('mass');
      expect(container.read(worksheetProvider).activeRowIndex, isNull);
    });

    test('onRowFocused does not set activeRowIndex', () {
      container.read(worksheetProvider.notifier).onRowFocused('length', 2);
      // Focus alone must NOT transfer active row ownership.
      expect(container.read(worksheetProvider).activeRowIndex, isNull);
    });

    test('onRowChanged sets activeRowIndex', () {
      container.read(worksheetProvider.notifier).onRowChanged('length', 3, '5');
      expect(container.read(worksheetProvider).activeRowIndex, 3);
    });

    test('onRowChanged updates the source row display value immediately', () {
      container
          .read(worksheetProvider.notifier)
          .onRowChanged('length', 0, '42');
      final template = predefinedWorksheets.firstWhere((t) => t.id == 'length');
      final values = container
          .read(worksheetProvider)
          .valuesFor('length', template.rows.length);
      expect(values[0].text, '42');
    });

    test('empty input clears all other rows', () {
      final notifier = container.read(worksheetProvider.notifier);
      // First type a valid value so other rows have content.
      notifier.onRowChanged('length', 0, '1');
      // Now clear the source row.
      notifier.onRowChanged('length', 0, '');
      final template = predefinedWorksheets.firstWhere((t) => t.id == 'length');
      final values = container
          .read(worksheetProvider)
          .valuesFor('length', template.rows.length);
      // All non-source rows should be blank.
      for (var i = 1; i < values.length; i++) {
        expect(values[i].text, '', reason: 'row $i should be blank');
      }
    });

    test('switching worksheets preserves per-worksheet values', () {
      final notifier = container.read(worksheetProvider.notifier);
      notifier.onRowChanged('length', 0, '5');
      notifier.selectWorksheet('mass');
      notifier.onRowChanged('mass', 0, '10');
      notifier.selectWorksheet('length');

      final lengthTemplate = predefinedWorksheets.firstWhere(
        (t) => t.id == 'length',
      );
      final lengthValues = container
          .read(worksheetProvider)
          .valuesFor('length', lengthTemplate.rows.length);
      expect(lengthValues[0].text, '5');
    });

    test('other rows update immediately on change', () {
      container.read(worksheetProvider.notifier).onRowChanged('length', 0, '1');
      final template = predefinedWorksheets.firstWhere((t) => t.id == 'length');
      final values = container
          .read(worksheetProvider)
          .valuesFor('length', template.rows.length);
      // cm row should have a value (~100) immediately.
      expect(values[1].text, isNotEmpty);
      expect(double.tryParse(values[1].text), isNotNull);
    });

    test(
      'WorksheetState.valuesFor returns empty strings for unvisited worksheet',
      () {
        const state = WorksheetState(
          worksheetId: 'length',
          activeRowIndex: null,
          worksheetValues: {},
        );
        final values = state.valuesFor('length', 3);
        expect(
          values.map((v) => v.text).toList(),
          equals(['', '', '']),
        );
      },
    );
  });

  group('WorksheetNotifier persistence', () {
    test(
      'build initialises from empty persist state with no active template',
      () {
        final state = container.read(worksheetProvider);
        expect(state.worksheetId, isNull);
        expect(state.worksheetValues, isEmpty);
      },
    );

    test(
      'build leaves no active template when persisted ID is unrecognised',
      () async {
        final seeded = await TestRepositories.create();
        await seeded.prefs.setString(
          WorksheetRepository.prefsKey,
          '{"activeWorksheetId":"no_such_template","sources":{}}',
        );
        final c = ProviderContainer(overrides: seeded.overrides);
        addTearDown(c.dispose);
        expect(c.read(worksheetProvider).worksheetId, isNull);
      },
    );

    test('build restores active worksheet ID from persisted state', () async {
      final seeded = await TestRepositories.create();
      await seeded.worksheet.save(
        const WorksheetPersistState(
          activeWorksheetId: 'mass',
          sources: {},
        ),
      );
      final c = ProviderContainer(overrides: seeded.overrides);
      addTearDown(c.dispose);
      expect(c.read(worksheetProvider).worksheetId, 'mass');
    });

    test(
      'build seeds worksheet values by running engine for persisted sources',
      () async {
        final seeded = await TestRepositories.create();
        await seeded.worksheet.save(
          const WorksheetPersistState(
            activeWorksheetId: 'length',
            sources: {
              'length': WorksheetSourceEntry(rowIndex: 0, text: '1'),
            },
          ),
        );
        final c = ProviderContainer(overrides: seeded.overrides);
        addTearDown(c.dispose);

        final template = predefinedWorksheets.firstWhere(
          (t) => t.id == 'length',
        );
        final values = c
            .read(worksheetProvider)
            .valuesFor('length', template.rows.length);
        // Source row preserved as raw text.
        expect(values[0].text, '1');
        // Other rows derived — should be non-empty numeric values.
        expect(values[1].text, isNotEmpty);
        expect(double.tryParse(values[1].text), isNotNull);
      },
    );

    test(
      'engine error on restore is isolated to the affected template',
      () async {
        final seeded = await TestRepositories.create();
        await seeded.worksheet.save(
          const WorksheetPersistState(
            activeWorksheetId: 'length',
            sources: {
              'length': WorksheetSourceEntry(
                rowIndex: 0,
                text: 'not_a_real_unit_xyz',
              ),
            },
          ),
        );
        final c = ProviderContainer(overrides: seeded.overrides);
        addTearDown(c.dispose);

        // Should not throw.
        expect(() => c.read(worksheetProvider), returnsNormally);
      },
    );

    test('onRowChanged writes through to the repository', () async {
      container
          .read(worksheetProvider.notifier)
          .onRowChanged('length', 0, '5 ft');

      final persisted = repos.worksheet.load();
      expect(persisted.sources['length']!.rowIndex, 0);
      expect(persisted.sources['length']!.text, '5 ft');
    });

    test('selectWorksheet writes through the updated active ID', () async {
      container.read(worksheetProvider.notifier).selectWorksheet('mass');

      final persisted = repos.worksheet.load();
      expect(persisted.activeWorksheetId, 'mass');
    });

    test('multiple templates are restored independently', () async {
      final seeded = await TestRepositories.create();
      await seeded.worksheet.save(
        const WorksheetPersistState(
          activeWorksheetId: 'length',
          sources: {
            'length': WorksheetSourceEntry(rowIndex: 0, text: '1'),
            'mass': WorksheetSourceEntry(rowIndex: 0, text: '2'),
          },
        ),
      );
      final c = ProviderContainer(overrides: seeded.overrides);
      addTearDown(c.dispose);

      final lengthTemplate = predefinedWorksheets.firstWhere(
        (t) => t.id == 'length',
      );
      final massTemplate = predefinedWorksheets.firstWhere(
        (t) => t.id == 'mass',
      );

      final lengthValues = c
          .read(worksheetProvider)
          .valuesFor('length', lengthTemplate.rows.length);
      final massValues = c
          .read(worksheetProvider)
          .valuesFor('mass', massTemplate.rows.length);

      // Each template's source row shows its own persisted value.
      expect(lengthValues[0].text, '1');
      expect(massValues[0].text, '2');

      // Each template's other rows are derived independently.
      expect(lengthValues[1].text, isNotEmpty);
      expect(massValues[1].text, isNotEmpty);
      expect(lengthValues[1].text, isNot(equals(massValues[1].text)));
    });
  });

  group('WorksheetNotifier shared unit repository', () {
    test(
      'worksheet computations use the shared unitRepositoryProvider repo',
      () async {
        final seeded = await TestRepositories.create();

        final repo = UnitRepository.withPredefinedUnits();
        // Override the compiled euro rate with a synthetic test-only rate
        // (1 euro = 0.5 USD, i.e. 1 USD = 2 EUR), as a currency rate
        // refresh would via registerDynamic.
        repo.registerDynamic(
          const DerivedUnit(
            id: 'euro',
            aliases: ['EUR'],
            expression: '1|2 USD',
          ),
        );

        final c = ProviderContainer(
          overrides: [
            ...seeded.overrides,
            unitRepositoryProvider.overrideWithValue(repo),
          ],
        );
        addTearDown(c.dispose);

        final template = predefinedWorksheets.firstWhere(
          (t) => t.id == 'currency',
        );
        final usdIndex = template.rows.indexWhere(
          (r) => r.expression == 'USD',
        );
        final eurIndex = template.rows.indexWhere(
          (r) => r.expression == 'EUR',
        );

        c
            .read(worksheetProvider.notifier)
            .onRowChanged('currency', usdIndex, '1');

        final values = c
            .read(worksheetProvider)
            .valuesFor('currency', template.rows.length);
        expect(double.parse(values[eurIndex].text), closeTo(2.0, 1e-9));
      },
    );

    test(
      'recomputes display values for persisted sources when '
      'unitRepositoryVersionProvider increments',
      () async {
        final seeded = await TestRepositories.create();

        final template = predefinedWorksheets.firstWhere(
          (t) => t.id == 'currency',
        );
        final usdIndex = template.rows.indexWhere(
          (r) => r.expression == 'USD',
        );
        final eurIndex = template.rows.indexWhere(
          (r) => r.expression == 'EUR',
        );

        await seeded.worksheet.save(
          WorksheetPersistState(
            activeWorksheetId: 'currency',
            sources: {
              'currency': WorksheetSourceEntry(rowIndex: usdIndex, text: '1'),
            },
          ),
        );

        final c = ProviderContainer(overrides: seeded.overrides);
        addTearDown(c.dispose);

        // Initial value uses the compiled fallback rate
        // (1 euro = 1|0.861567 USD, so 1 USD ~= 0.861567 EUR).
        final before = c
            .read(worksheetProvider)
            .valuesFor('currency', template.rows.length);
        expect(double.parse(before[eurIndex].text), closeTo(0.861567, 1e-4));

        // Simulate a currency rate refresh (synthetic test-only rate:
        // 1 euro = 0.5 USD, i.e. 1 USD = 2 EUR) and notify via the version
        // counter.
        final repo = c.read(unitRepositoryProvider);
        repo.registerDynamic(
          const DerivedUnit(
            id: 'euro',
            aliases: ['EUR'],
            expression: '1|2 USD',
          ),
        );
        c.read(unitRepositoryVersionProvider.notifier).increment();

        final after = c
            .read(worksheetProvider)
            .valuesFor('currency', template.rows.length);
        expect(double.parse(after[eurIndex].text), closeTo(2.0, 1e-9));
      },
    );

    test(
      'templates with no persisted source remain blank after '
      'unitRepositoryVersionProvider increments',
      () async {
        final seeded = await TestRepositories.create();
        final c = ProviderContainer(overrides: seeded.overrides);
        addTearDown(c.dispose);

        // No persisted sources at all.
        c.read(worksheetProvider);
        c.read(unitRepositoryVersionProvider.notifier).increment();

        final massTemplate = predefinedWorksheets.firstWhere(
          (t) => t.id == 'mass',
        );
        final values = c
            .read(worksheetProvider)
            .valuesFor('mass', massTemplate.rows.length);
        expect(values.every((v) => v.text == ''), isTrue);
      },
    );

    test(
      'recompute after unitRepositoryVersionProvider increment is isolated '
      'to affected templates',
      () async {
        final seeded = await TestRepositories.create();

        final currencyTemplate = predefinedWorksheets.firstWhere(
          (t) => t.id == 'currency',
        );
        final usdIndex = currencyTemplate.rows.indexWhere(
          (r) => r.expression == 'USD',
        );
        final eurIndex = currencyTemplate.rows.indexWhere(
          (r) => r.expression == 'EUR',
        );

        await seeded.worksheet.save(
          WorksheetPersistState(
            activeWorksheetId: 'currency',
            sources: {
              'currency': WorksheetSourceEntry(rowIndex: usdIndex, text: '1'),
              // Out-of-range row index simulates a template whose row count
              // shrank since this source was persisted.
              'mass': const WorksheetSourceEntry(rowIndex: 99, text: '1'),
            },
          ),
        );

        final c = ProviderContainer(overrides: seeded.overrides);
        addTearDown(c.dispose);

        final repo = c.read(unitRepositoryProvider);
        repo.registerDynamic(
          const DerivedUnit(
            id: 'euro',
            aliases: ['EUR'],
            expression: '1|2 USD',
          ),
        );

        expect(
          () => c.read(unitRepositoryVersionProvider.notifier).increment(),
          returnsNormally,
        );

        final currencyValues = c
            .read(worksheetProvider)
            .valuesFor('currency', currencyTemplate.rows.length);
        expect(
          double.parse(currencyValues[eurIndex].text),
          closeTo(2.0, 1e-9),
        );

        final massTemplate = predefinedWorksheets.firstWhere(
          (t) => t.id == 'mass',
        );
        final massValues = c
            .read(worksheetProvider)
            .valuesFor('mass', massTemplate.rows.length);
        expect(massValues.every((v) => v.text == ''), isTrue);
      },
    );
  });

  group('WorksheetNotifier unit list rows', () {
    // Length rows: 3 = in, 4 = ft, 5 = ft;in, 7 = m.
    const inch = 3;
    const foot = 4;
    const footInch = 5;
    const meter = 7;

    List<String> lengthTexts(ProviderContainer c) {
      final template = predefinedWorksheets.firstWhere(
        (t) => t.id == 'length',
      );
      return [
        for (final v
            in c
                .read(worksheetProvider)
                .valuesFor('length', template.rows.length))
          v.text,
      ];
    }

    test('a unit list target row shows the breakdown', () {
      container
          .read(worksheetProvider.notifier)
          .onRowChanged('length', meter, '1');
      expect(lengthTexts(container)[footInch], '3;3.3700787');
    });

    test('editing one segment keeps the other segments', () {
      final notifier = container.read(worksheetProvider.notifier);
      notifier.onRowChanged('length', meter, '1');
      notifier.onRowChanged('length', footInch, '4;3.3700787');
      final texts = lengthTexts(container);
      expect(texts[footInch], '4;3.3700787');
      expect(container.read(worksheetProvider).activeRowIndex, footInch);
      expect(double.parse(texts[inch]), closeTo(51.3700787, 1e-6));
    });

    test('an unnormalized source is kept', () {
      container
          .read(worksheetProvider.notifier)
          .onRowChanged('length', footInch, ';15');
      final texts = lengthTexts(container);
      expect(texts[footInch], ';15');
      expect(texts[foot], '1.25');
    });

    test('the row is normalized when another row receives input', () {
      final notifier = container.read(worksheetProvider.notifier);
      notifier.onRowChanged('length', footInch, ';15');
      notifier.onRowChanged('length', inch, '15');
      expect(lengthTexts(container)[footInch], '1;3');
    });

    test('a restored unit list source recomputes the other rows', () async {
      final seeded = await TestRepositories.create();
      await seeded.worksheet.save(
        const WorksheetPersistState(
          activeWorksheetId: 'length',
          sources: {
            'length': WorksheetSourceEntry(rowIndex: footInch, text: '5;3'),
          },
        ),
      );
      final c = ProviderContainer(overrides: seeded.overrides);
      addTearDown(c.dispose);
      final texts = lengthTexts(c);
      expect(texts[footInch], '5;3');
      expect(texts[inch], '63');
    });

    Future<ProviderContainer> restoreLength(int rowIndex, String text) async {
      final seeded = await TestRepositories.create();
      await seeded.worksheet.save(
        WorksheetPersistState(
          activeWorksheetId: 'length',
          sources: {
            'length': WorksheetSourceEntry(rowIndex: rowIndex, text: text),
          },
        ),
      );
      final c = ProviderContainer(overrides: seeded.overrides);
      addTearDown(c.dispose);
      return c;
    }

    test(
      'a saved value with one part on a unit list row is not restored',
      () async {
        // A value saved on the yard row before the foot-inch row was added
        // comes back at the foot-inch row's index.
        final c = await restoreLength(footInch, '100');
        expect(lengthTexts(c).every((t) => t.isEmpty), isTrue);
      },
    );

    test(
      'a saved value with too many parts on a unit list row is not restored',
      () async {
        final c = await restoreLength(footInch, '1;2;3');
        expect(lengthTexts(c).every((t) => t.isEmpty), isTrue);
      },
    );

    test('a saved unit list value on a plain row is not restored', () async {
      final c = await restoreLength(meter, '5;3');
      expect(lengthTexts(c).every((t) => t.isEmpty), isTrue);
    });

    test(
      'a saved value on a row that no longer exists is not restored',
      () async {
        final c = await restoreLength(99, '1');
        expect(lengthTexts(c).every((t) => t.isEmpty), isTrue);
      },
    );

    test('a unit list source is saved as its joined segment texts', () {
      container
          .read(worksheetProvider.notifier)
          .onRowChanged('length', footInch, '5;3');
      final saved = repos.worksheet.load().sources['length']!;
      expect(saved.rowIndex, footInch);
      expect(saved.text, '5;3');
    });
  });

  group('worksheetRowMemberNamesProvider', () {
    test('gives the member names of each unit list row', () {
      final names = container.read(worksheetRowMemberNamesProvider('length'));
      expect(names[5], ['foot', 'inch']);
      expect(names[4], isNull);
    });
  });

  group('worksheetRowMembersProvider', () {
    test('gives the member texts of each unit list row', () {
      final members = container.read(worksheetRowMembersProvider('length'));
      final template = predefinedWorksheets.firstWhere(
        (t) => t.id == 'length',
      );
      expect(members, hasLength(template.rows.length));
      expect(members[5], ['ft', 'in']);
    });

    test('gives null for rows that are not unit list rows', () {
      final members = container.read(worksheetRowMembersProvider('length'));
      expect(members[4], isNull);
    });

    test('gives symbol members for the angle template', () {
      final members = container.read(worksheetRowMembersProvider('angle'));
      expect(members.whereType<List<String>>(), [
        ['°', '′', '″'],
      ]);
    });
  });
}
