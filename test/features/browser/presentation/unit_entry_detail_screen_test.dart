import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:unitary/core/domain/models/browse_entry.dart';
import 'package:unitary/core/domain/models/dimension.dart';
import 'package:unitary/core/domain/models/function.dart';
import 'package:unitary/core/domain/models/quantity.dart';
import 'package:unitary/core/domain/models/unit.dart';
import 'package:unitary/core/domain/models/unit_list.dart';
import 'package:unitary/core/domain/models/unit_repository.dart';
import 'package:unitary/core/domain/models/unit_repository_provider.dart';
import 'package:unitary/features/browser/presentation/unit_entry_detail_screen.dart';
import 'package:unitary/features/currency/data/currency_rate_repository.dart';
import 'package:unitary/features/currency/state/currency_provider.dart';
import 'package:unitary/shared/utils/copy_to_clipboard.dart';

import '../../../helpers/pump_app.dart';
import '../../../helpers/repository_overrides.dart';

// ---------------------------------------------------------------------------
// Helpers
// ---------------------------------------------------------------------------

late TestRepositories _repos;

Future<void> _setUpRepos() async {
  _repos = await TestRepositories.create();
}

/// Builds a [CurrencyRateRepository] pre-seeded with [rates] (keyed by unit
/// ID, as stored by `CurrencyService`).
Future<CurrencyRateRepository> _buildSeededCurrencyRateRepo(
  Map<String, CurrencyRateEntry> rates,
) async {
  final seeded = await TestRepositories.create();
  await seeded.currencyRate.save(
    CurrencyRates(updatedAt: DateTime.utc(2026, 6, 6), rates: rates),
  );
  return seeded.currencyRate;
}

Future<void> _pumpScreen(
  WidgetTester tester,
  String primaryId,
  BrowseEntryKind kind,
  UnitRepository repo, {
  CurrencyRateRepository? currencyRateRepo,
  bool systemConfirmsCopies = false,
}) {
  return pumpApp(
    tester,
    UnitEntryDetailScreen(primaryId: primaryId, kind: kind, repo: repo),
    repos: _repos,
    overrides: [
      if (currencyRateRepo != null)
        currencyRateRepositoryProvider.overrideWithValue(currencyRateRepo),
      systemConfirmsCopyProvider.overrideWithValue(systemConfirmsCopies),
    ],
  );
}

// ---------------------------------------------------------------------------
// Test repository builder
// ---------------------------------------------------------------------------

UnitRepository _buildRepo() {
  final repo = UnitRepository();
  repo.register(const PrimitiveUnit(id: 'm'));
  repo.register(
    const DerivedUnit(
      id: 'ft',
      aliases: ['foot', 'feet'],
      expression: '0.3048 m',
    ),
  );
  repo.register(
    const PrimitiveUnit(
      id: 'kg',
      description: 'The SI unit of mass.',
    ),
  );
  repo.register(
    const PrimitiveUnit(id: 'rad', isDimensionless: true),
  );
  repo.register(
    const DerivedUnit(id: 'noexpr', expression: 'unknownXYZ'),
  );
  return repo;
}

/// Repository with currency-shaped units: `euro` (alias `EUR`), the
/// precious-metal pair `goldprice`/`goldounce` (alias `XAU`), and a
/// non-currency `meter` for negative tests.
UnitRepository _buildCurrencyRepo() {
  final repo = UnitRepository();
  repo.register(const PrimitiveUnit(id: 'US\$'));
  repo.register(const PrimitiveUnit(id: 'troyounce'));
  repo.register(const PrimitiveUnit(id: 'meter'));
  repo.register(
    const DerivedUnit(id: 'euro', aliases: ['EUR'], expression: '1.09 US\$'),
  );
  repo.register(
    const DerivedUnit(id: 'goldprice', expression: '4616.49 US\$/troyounce'),
  );
  repo.register(
    const DerivedUnit(
      id: 'goldounce',
      aliases: ['XAU'],
      expression: 'goldprice troyounce',
    ),
  );
  return repo;
}

UnitRepository _buildRepoWithPrefix() {
  final repo = UnitRepository();
  repo.register(const PrimitiveUnit(id: 'm'));
  repo.registerPrefix(
    const PrefixUnit(
      id: 'kilo',
      aliases: ['k'],
      expression: '1e3',
      description: 'SI prefix for 1000.',
    ),
  );
  return repo;
}

UnitRepository _buildRepoWithFunction() {
  final repo = UnitRepository();
  repo.register(const PrimitiveUnit(id: 'm'));
  repo.register(const PrimitiveUnit(id: 'K'));
  repo.registerFunction(
    DefinedFunction(
      id: 'tempC',
      aliases: ['celsius'],
      params: ['x'],
      forward: 'x + 273.15',
      inverse: 'tempC - 273.15',
    ),
  );
  return repo;
}

UnitRepository _buildRepoWithUnitLists() {
  final repo = UnitRepository();
  repo.register(const PrimitiveUnit(id: 's'));
  repo.register(const DerivedUnit(id: 'hr', expression: '3600 s'));
  repo.register(const DerivedUnit(id: 'min', expression: '60 s'));
  repo.register(const DerivedUnit(id: 'sec', expression: 's'));
  repo.registerUnitList(UnitListAlias.fromDefinition('hms', 'hr;min;sec'));
  repo.registerUnitList(
    UnitListAlias.fromDefinition(
      'hm',
      'hr;min',
      description: 'hours and minutes',
    ),
  );
  return repo;
}

UnitRepository _buildRepoWithPiecewise() {
  final repo = UnitRepository();
  repo.register(const PrimitiveUnit(id: 'K'));
  final gasmark = PiecewiseFunction(
    id: 'gasmark',
    outputUnit: Quantity(1, Dimension({'K': 1})),
    noerror: false,
    points: const [
      (1.0, 413.7055555555),
      (2.0, 424.8166666666),
      (3.0, 435.9277777777),
    ],
  );
  repo.registerFunction(gasmark);
  return repo;
}

/// Piecewise function with [outputUnitExpression] set so the output column
/// header prefers the expression string over the canonical dimension string.
UnitRepository _buildRepoWithPiecewiseUnitExpr() {
  final repo = UnitRepository();
  repo.register(const PrimitiveUnit(id: 'K'));
  final func = PiecewiseFunction(
    id: 'mypiecewise',
    outputUnit: Quantity(1, Dimension({'K': 1})),
    outputUnitExpression: 'degR',
    noerror: false,
    points: const [(1.0, 413.7), (2.0, 424.8)],
  );
  repo.registerFunction(func);
  return repo;
}

/// Functions with explicit domain/range constraints for testing the
/// Domain / Range display section.
UnitRepository _buildRepoWithConstrainedFunctions() {
  final repo = UnitRepository();
  repo.register(const PrimitiveUnit(id: 'K'));

  // Function whose domain has a named unit expression (e.g. 'deg').
  repo.registerFunction(
    DefinedFunction(
      id: 'withDegDomain',
      params: ['lat'],
      forward: 'lat + 1',
      domain: [
        QuantitySpec(
          quantity: Quantity.unity,
          unitExpression: 'deg',
          min: const Bound(0, closed: true),
          max: const Bound(90, closed: true),
        ),
      ],
      range: QuantitySpec(
        quantity: Quantity(1, Dimension({'K': 1})),
        unitExpression: 'K',
      ),
    ),
  );

  // Function whose domain has unitExpression == '1' (shown as "dimensionless").
  repo.registerFunction(
    DefinedFunction(
      id: 'withDimensionlessDomain',
      params: ['x'],
      forward: 'x + 1',
      domain: [
        QuantitySpec(
          quantity: Quantity.unity,
          unitExpression: '1',
        ),
      ],
    ),
  );

  // Function whose domain has a K-dimensioned quantity but no unitExpression
  // (falls back to canonical representation 'K').
  repo.registerFunction(
    DefinedFunction(
      id: 'withKDomain',
      params: ['temp'],
      forward: 'temp + 273.15',
      domain: [
        QuantitySpec(
          quantity: Quantity(1, Dimension({'K': 1})),
        ),
      ],
    ),
  );

  return repo;
}

// ---------------------------------------------------------------------------
// Tests
// ---------------------------------------------------------------------------

void main() {
  setUp(_setUpRepos);

  group('UnitEntryDetailScreen — unit kind', () {
    testWidgets('shows name section', (tester) async {
      final repo = _buildRepo();
      await _pumpScreen(tester, 'm', BrowseEntryKind.unit, repo);
      expect(find.text('Name'), findsOneWidget);
      expect(find.text('m'), findsAtLeastNWidgets(1));
    });

    testWidgets('type section shows Primitive unit for primitive', (
      tester,
    ) async {
      final repo = _buildRepo();
      await _pumpScreen(tester, 'm', BrowseEntryKind.unit, repo);
      expect(find.text('Type'), findsOneWidget);
      expect(find.text('Primitive unit'), findsOneWidget);
    });

    testWidgets(
      'type section shows Primitive unit (dimensionless) for dimensionless primitive',
      (
        tester,
      ) async {
        final repo = _buildRepo();
        await _pumpScreen(tester, 'rad', BrowseEntryKind.unit, repo);
        expect(find.text('Type'), findsOneWidget);
        expect(find.text('Primitive unit (dimensionless)'), findsOneWidget);
      },
    );

    testWidgets('type section shows Derived unit for derived unit', (
      tester,
    ) async {
      final repo = _buildRepo();
      await _pumpScreen(tester, 'ft', BrowseEntryKind.unit, repo);
      expect(find.text('Type'), findsOneWidget);
      expect(find.text('Derived unit'), findsOneWidget);
    });

    testWidgets('definition section absent for primitive unit', (tester) async {
      final repo = _buildRepo();
      await _pumpScreen(tester, 'm', BrowseEntryKind.unit, repo);
      expect(find.text('Definition'), findsNothing);
    });

    testWidgets('shows definition expression for derived unit', (tester) async {
      final repo = _buildRepo();
      await _pumpScreen(tester, 'ft', BrowseEntryKind.unit, repo);
      expect(find.text('Definition'), findsOneWidget);
      expect(find.text('0.3048 m'), findsAtLeastNWidgets(1));
    });

    testWidgets('aliases section shown when unit has aliases', (tester) async {
      final repo = _buildRepo();
      await _pumpScreen(tester, 'ft', BrowseEntryKind.unit, repo);
      expect(find.text('Aliases'), findsOneWidget);
      expect(find.text('feet, foot'), findsOneWidget);
    });

    testWidgets('aliases section absent when unit has no aliases', (
      tester,
    ) async {
      final repo = _buildRepo();
      await _pumpScreen(tester, 'm', BrowseEntryKind.unit, repo);
      expect(find.text('Aliases'), findsNothing);
    });

    testWidgets('description section shown when present', (tester) async {
      final repo = _buildRepo();
      await _pumpScreen(tester, 'kg', BrowseEntryKind.unit, repo);
      expect(find.text('Description'), findsOneWidget);
      expect(find.text('The SI unit of mass.'), findsOneWidget);
    });

    testWidgets('description section absent when null', (tester) async {
      final repo = _buildRepo();
      await _pumpScreen(tester, 'm', BrowseEntryKind.unit, repo);
      expect(find.text('Description'), findsNothing);
    });

    testWidgets('value section shown for resolvable unit', (tester) async {
      final repo = _buildRepo();
      await _pumpScreen(tester, 'm', BrowseEntryKind.unit, repo);
      expect(find.text('Value'), findsOneWidget);
      // The formatted quantity contains the unit dimension.
      expect(find.textContaining('m'), findsAtLeastNWidgets(1));
    });

    testWidgets('value section absent on resolution failure', (tester) async {
      final repo = _buildRepo();
      await _pumpScreen(tester, 'noexpr', BrowseEntryKind.unit, repo);
      expect(find.text('Value'), findsNothing);
    });

    testWidgets('shows not-found message for unknown id', (tester) async {
      final repo = _buildRepo();
      await _pumpScreen(tester, 'xyz_missing', BrowseEntryKind.unit, repo);
      expect(find.textContaining('Unit not found'), findsOneWidget);
    });
  });

  group('UnitEntryDetailScreen — prefix kind', () {
    testWidgets('type section shows Prefix', (tester) async {
      final repo = _buildRepoWithPrefix();
      await _pumpScreen(tester, 'kilo', BrowseEntryKind.prefix, repo);
      expect(find.text('Type'), findsOneWidget);
      expect(find.text('Prefix'), findsOneWidget);
    });

    testWidgets('definition section shows expression', (tester) async {
      final repo = _buildRepoWithPrefix();
      await _pumpScreen(tester, 'kilo', BrowseEntryKind.prefix, repo);
      expect(find.text('Definition'), findsOneWidget);
      expect(find.text('1e3'), findsOneWidget);
    });

    testWidgets('aliases section shown when prefix has aliases', (
      tester,
    ) async {
      final repo = _buildRepoWithPrefix();
      await _pumpScreen(tester, 'kilo', BrowseEntryKind.prefix, repo);
      expect(find.text('Aliases'), findsOneWidget);
      expect(find.text('k'), findsOneWidget);
    });

    testWidgets('description section shown when present', (tester) async {
      final repo = _buildRepoWithPrefix();
      await _pumpScreen(tester, 'kilo', BrowseEntryKind.prefix, repo);
      expect(find.text('Description'), findsOneWidget);
      expect(find.text('SI prefix for 1000.'), findsOneWidget);
    });

    testWidgets('value section shows resolved scale factor', (tester) async {
      final repo = _buildRepoWithPrefix();
      await _pumpScreen(tester, 'kilo', BrowseEntryKind.prefix, repo);
      expect(find.text('Value'), findsOneWidget);
      // kilo resolves to 1000 (dimensionless).
      expect(find.textContaining('1000'), findsAtLeastNWidgets(1));
    });

    testWidgets('value section absent for function', (tester) async {
      final repo = _buildRepoWithFunction();
      await _pumpScreen(tester, 'tempC', BrowseEntryKind.function, repo);
      expect(find.text('Value'), findsNothing);
    });
  });

  group('UnitEntryDetailScreen — unit list kind', () {
    testWidgets('shows the name section', (tester) async {
      await _pumpScreen(
        tester,
        'hms',
        BrowseEntryKind.unitList,
        _buildRepoWithUnitLists(),
      );
      expect(find.text('Name'), findsOneWidget);
      expect(find.text('hms'), findsAtLeastNWidgets(1));
    });

    testWidgets('type section shows Unit list', (tester) async {
      await _pumpScreen(
        tester,
        'hms',
        BrowseEntryKind.unitList,
        _buildRepoWithUnitLists(),
      );
      expect(find.text('Type'), findsOneWidget);
      expect(find.text('Unit list'), findsOneWidget);
    });

    testWidgets('definition section shows the definition text', (
      tester,
    ) async {
      await _pumpScreen(
        tester,
        'hms',
        BrowseEntryKind.unitList,
        _buildRepoWithUnitLists(),
      );
      expect(find.text('Definition'), findsOneWidget);
      expect(find.text('hr;min;sec'), findsOneWidget);
    });

    testWidgets('no Value or Aliases section', (tester) async {
      await _pumpScreen(
        tester,
        'hms',
        BrowseEntryKind.unitList,
        _buildRepoWithUnitLists(),
      );
      expect(find.text('Value'), findsNothing);
      expect(find.text('Aliases'), findsNothing);
      expect(find.text('Description'), findsNothing);
    });

    testWidgets('description section shown when present', (tester) async {
      await _pumpScreen(
        tester,
        'hm',
        BrowseEntryKind.unitList,
        _buildRepoWithUnitLists(),
      );
      expect(find.text('Description'), findsOneWidget);
      expect(find.text('hours and minutes'), findsOneWidget);
    });

    testWidgets('sections are in order Name, Type, Description, Definition', (
      tester,
    ) async {
      await _pumpScreen(
        tester,
        'hm',
        BrowseEntryKind.unitList,
        _buildRepoWithUnitLists(),
      );
      final ys = [
        for (final title in ['Name', 'Type', 'Description', 'Definition'])
          tester.getTopLeft(find.text(title)).dy,
      ];
      expect(ys, orderedEquals([...ys]..sort()));
    });

    testWidgets('unknown unit list shows a not-found message', (tester) async {
      await _pumpScreen(
        tester,
        'nope',
        BrowseEntryKind.unitList,
        _buildRepoWithUnitLists(),
      );
      expect(find.text('Unit list not found: nope'), findsOneWidget);
    });
  });

  group('UnitEntryDetailScreen — function kind', () {
    testWidgets('shows name section', (tester) async {
      final repo = _buildRepoWithFunction();
      await _pumpScreen(tester, 'tempC', BrowseEntryKind.function, repo);
      expect(find.text('Name'), findsOneWidget);
      expect(find.text('tempC'), findsAtLeastNWidgets(1));
    });

    testWidgets('aliases section shown when function has aliases', (
      tester,
    ) async {
      final repo = _buildRepoWithFunction();
      await _pumpScreen(tester, 'tempC', BrowseEntryKind.function, repo);
      expect(find.text('Aliases'), findsOneWidget);
      expect(find.text('celsius'), findsOneWidget);
    });

    testWidgets('type section shows Function for defined function', (
      tester,
    ) async {
      final repo = _buildRepoWithFunction();
      await _pumpScreen(tester, 'tempC', BrowseEntryKind.function, repo);
      expect(find.text('Type'), findsOneWidget);
      expect(find.text('Function'), findsOneWidget);
    });

    testWidgets('definition shows signature and forward expression', (
      tester,
    ) async {
      final repo = _buildRepoWithFunction();
      await _pumpScreen(tester, 'tempC', BrowseEntryKind.function, repo);
      expect(find.text('Definition'), findsOneWidget);
      expect(find.text('tempC(x) = x + 273.15'), findsOneWidget);
    });

    testWidgets('inverse section shown when function has inverse', (
      tester,
    ) async {
      final repo = _buildRepoWithFunction();
      await _pumpScreen(tester, 'tempC', BrowseEntryKind.function, repo);
      expect(find.text('Inverse'), findsOneWidget);
    });

    testWidgets('value section absent for function', (tester) async {
      final repo = _buildRepoWithFunction();
      await _pumpScreen(tester, 'tempC', BrowseEntryKind.function, repo);
      expect(find.text('Value'), findsNothing);
    });

    testWidgets('shows not-found message for unknown function id', (
      tester,
    ) async {
      final repo = _buildRepoWithFunction();
      await _pumpScreen(tester, 'unknownFn', BrowseEntryKind.function, repo);
      expect(find.textContaining('Function not found'), findsOneWidget);
    });
  });

  group('UnitEntryDetailScreen — piecewise function', () {
    testWidgets('type section shows Piecewise linear function', (tester) async {
      final repo = _buildRepoWithPiecewise();
      await _pumpScreen(tester, 'gasmark', BrowseEntryKind.function, repo);
      expect(find.text('Type'), findsOneWidget);
      expect(find.text('Piecewise linear function'), findsOneWidget);
    });

    testWidgets('shows table in definition section', (tester) async {
      final repo = _buildRepoWithPiecewise();
      await _pumpScreen(tester, 'gasmark', BrowseEntryKind.function, repo);
      expect(find.text('Definition'), findsOneWidget);
      // 3 data points + 1 header row — each data row shows the x value.
      expect(find.textContaining('1'), findsAtLeastNWidgets(1));
      expect(find.textContaining('2'), findsAtLeastNWidgets(1));
      expect(find.textContaining('3'), findsAtLeastNWidgets(1));
    });

    testWidgets('does not show Domain / Range or Values sections', (
      tester,
    ) async {
      final repo = _buildRepoWithPiecewise();
      await _pumpScreen(tester, 'gasmark', BrowseEntryKind.function, repo);
      expect(find.text('Domain / Range'), findsNothing);
      expect(find.text('Values'), findsNothing);
    });

    testWidgets(
      'table output header uses canonical rep when outputUnitExpression is null',
      (tester) async {
        // gasmark has outputUnit dimension {K:1} and no outputUnitExpression.
        final repo = _buildRepoWithPiecewise();
        await _pumpScreen(tester, 'gasmark', BrowseEntryKind.function, repo);
        expect(find.text('Output (K)'), findsOneWidget);
      },
    );

    testWidgets(
      'table output header prefers outputUnitExpression over canonical rep',
      (tester) async {
        // mypiecewise has K dimension but outputUnitExpression == 'degR'.
        final repo = _buildRepoWithPiecewiseUnitExpr();
        await _pumpScreen(
          tester,
          'mypiecewise',
          BrowseEntryKind.function,
          repo,
        );
        expect(find.text('Output (degR)'), findsOneWidget);
        // The canonical rep ('K') should NOT appear as the header.
        expect(find.text('Output (K)'), findsNothing);
      },
    );
  });

  group('UnitEntryDetailScreen — function domain/range display', () {
    testWidgets('shows Domain / Range section when domain is constrained', (
      tester,
    ) async {
      final repo = _buildRepoWithConstrainedFunctions();
      await _pumpScreen(
        tester,
        'withDegDomain',
        BrowseEntryKind.function,
        repo,
      );
      expect(find.text('Domain / Range'), findsOneWidget);
    });

    testWidgets('does not show Domain / Range section when unconstrained', (
      tester,
    ) async {
      final repo = _buildRepoWithFunction();
      await _pumpScreen(tester, 'tempC', BrowseEntryKind.function, repo);
      expect(find.text('Domain / Range'), findsNothing);
    });

    testWidgets('domain shows unitExpression string and bounds', (
      tester,
    ) async {
      final repo = _buildRepoWithConstrainedFunctions();
      await _pumpScreen(
        tester,
        'withDegDomain',
        BrowseEntryKind.function,
        repo,
      );
      // "Argument lat: deg [0, 90]"
      expect(
        find.text('Argument lat: deg [0, 90]'),
        findsOneWidget,
      );
    });

    testWidgets('domain shows "dimensionless" when unitExpression is "1"', (
      tester,
    ) async {
      final repo = _buildRepoWithConstrainedFunctions();
      await _pumpScreen(
        tester,
        'withDimensionlessDomain',
        BrowseEntryKind.function,
        repo,
      );
      expect(find.text('Argument x: dimensionless'), findsOneWidget);
    });

    testWidgets(
      'domain falls back to canonical representation when no unitExpression',
      (tester) async {
        final repo = _buildRepoWithConstrainedFunctions();
        await _pumpScreen(
          tester,
          'withKDomain',
          BrowseEntryKind.function,
          repo,
        );
        expect(find.text('Argument temp: K'), findsOneWidget);
      },
    );

    testWidgets('range shows unitExpression string', (tester) async {
      final repo = _buildRepoWithConstrainedFunctions();
      await _pumpScreen(
        tester,
        'withDegDomain',
        BrowseEntryKind.function,
        repo,
      );
      // Range has unitExpression: 'K'.
      expect(find.text('Range: K'), findsOneWidget);
    });
  });

  group('UnitEntryDetailScreen — long-press copy', () {
    List<MethodCall> clipboardCalls = [];

    setUp(() {
      clipboardCalls = [];
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(
            SystemChannels.platform,
            (call) async {
              if (call.method == 'Clipboard.setData') {
                clipboardCalls.add(call);
              }
              return null;
            },
          );
    });

    tearDown(() {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(SystemChannels.platform, null);
    });

    String? lastClipboardText() {
      if (clipboardCalls.isEmpty) {
        return null;
      }
      final args = clipboardCalls.last.arguments as Map;
      return (args['text'] as String?) ??
          (args['data'] as Map?)?['text'] as String?;
    }

    testWidgets('long-pressing Name copies the unit id and shows snack bar', (
      tester,
    ) async {
      final repo = _buildRepo();
      await _pumpScreen(tester, 'm', BrowseEntryKind.unit, repo);
      // The 'm' text under the Name heading is copyable.
      await tester.longPress(find.text('m').first);
      await tester.pump();
      expect(lastClipboardText(), 'm');
      expect(find.text('Copied: m'), findsOneWidget);
    });

    testWidgets('a copy shows no snackbar when the system confirms it', (
      tester,
    ) async {
      await _pumpScreen(
        tester,
        'm',
        BrowseEntryKind.unit,
        _buildRepo(),
        systemConfirmsCopies: true,
      );
      await tester.longPress(find.text('m').first);
      await tester.pump();
      expect(lastClipboardText(), 'm');
      expect(find.byType(SnackBar), findsNothing);
    });

    testWidgets('long-pressing Definition copies expression for derived unit', (
      tester,
    ) async {
      // Use 'ft' (derived unit) since primitive units have no Definition section.
      final repo = _buildRepo();
      await _pumpScreen(tester, 'ft', BrowseEntryKind.unit, repo);
      await tester.longPress(find.text('0.3048 m').first);
      await tester.pump();
      expect(lastClipboardText(), '0.3048 m');
    });

    testWidgets('long-pressing Value copies the formatted quantity', (
      tester,
    ) async {
      final repo = _buildRepo();
      await _pumpScreen(tester, 'm', BrowseEntryKind.unit, repo);
      // 'm' resolves to Quantity(1, {m:1}); formatted as '1 m'.
      await tester.longPress(find.text('1 m'));
      await tester.pump();
      expect(lastClipboardText(), '1 m');
    });

    testWidgets('long-pressing Name copies the function id', (tester) async {
      final repo = _buildRepoWithFunction();
      await _pumpScreen(tester, 'tempC', BrowseEntryKind.function, repo);
      await tester.longPress(find.text('tempC').first);
      await tester.pump();
      expect(lastClipboardText(), 'tempC');
    });

    testWidgets('copyable text exposes a Copy custom semantics action', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      final repo = _buildRepo();
      await _pumpScreen(tester, 'ft', BrowseEntryKind.unit, repo);

      // Find the first node exposing the "Copy" custom action (the Name
      // section's copyable text, 'ft').
      SemanticsNode? found;
      bool visit(SemanticsNode node) {
        if (found != null) {
          return false;
        }
        final ids = node.getSemanticsData().customSemanticsActionIds;
        if (ids != null) {
          for (final id in ids) {
            if (CustomSemanticsAction.getAction(id)?.label == 'Copy') {
              found = node;
              return false;
            }
          }
        }
        node.visitChildren(visit);
        return true;
      }

      var root = tester.getSemantics(find.byType(MaterialApp));
      while (root.parent != null) {
        root = root.parent!;
      }
      visit(root);
      expect(found, isNotNull);

      // Invoking the action copies the text, same as the long press.
      final actionId = CustomSemanticsAction.getIdentifier(
        const CustomSemanticsAction(label: 'Copy'),
      );
      found!.owner!.performAction(
        found!.id,
        SemanticsAction.customAction,
        actionId,
      );
      await tester.pump();
      expect(lastClipboardText(), 'ft');

      handle.dispose();
    });
  });

  group('UnitEntryDetailScreen — live unitRepositoryProvider path', () {
    setUpAll(_setUpRepos);

    testWidgets('uses unitRepositoryProvider when repo is null', (
      tester,
    ) async {
      final liveRepo = UnitRepository();
      liveRepo.register(const PrimitiveUnit(id: 'm'));
      liveRepo.register(
        const DerivedUnit(id: 'ft', expression: '0.3048 m'),
      );

      await pumpApp(
        tester,
        const UnitEntryDetailScreen(
          primaryId: 'ft',
          kind: BrowseEntryKind.unit,
        ),
        repos: _repos,
        overrides: [unitRepositoryProvider.overrideWithValue(liveRepo)],
      );

      // Expression appears in both the Definition and Value sections.
      expect(find.text('0.3048 m'), findsAtLeastNWidgets(1));
    });

    testWidgets('reflects dynamic unit expression from live repo', (
      tester,
    ) async {
      final liveRepo = UnitRepository();
      liveRepo.register(const PrimitiveUnit(id: 'm'));
      liveRepo.register(
        const DerivedUnit(id: 'ft', expression: '0.3048 m'),
      );
      // Shadow with dynamic rate (simulates currency update).
      liveRepo.registerDynamic(
        const DerivedUnit(id: 'ft', expression: '0.9999 m'),
      );

      await pumpApp(
        tester,
        const UnitEntryDetailScreen(
          primaryId: 'ft',
          kind: BrowseEntryKind.unit,
        ),
        repos: _repos,
        overrides: [unitRepositoryProvider.overrideWithValue(liveRepo)],
      );

      // Dynamic expression shadows compiled one.
      expect(find.text('0.9999 m'), findsAtLeastNWidgets(1));
      expect(find.text('0.3048 m'), findsNothing);
    });
  });

  group('UnitEntryDetailScreen — currency last-updated section', () {
    testWidgets('shown for a standard currency with a fetched rate', (
      tester,
    ) async {
      final repo = _buildCurrencyRepo();
      final currencyRateRepo = await _buildSeededCurrencyRateRepo({
        'euro': const CurrencyRateEntry(rate: 1.09, date: '2026-06-06'),
      });
      await _pumpScreen(
        tester,
        'euro',
        BrowseEntryKind.unit,
        repo,
        currencyRateRepo: currencyRateRepo,
      );
      expect(find.text('Last updated'), findsOneWidget);
      expect(find.text('Jun 6, 2026'), findsOneWidget);
    });

    testWidgets('shown for a precious metal ounce unit via its price unit', (
      tester,
    ) async {
      final repo = _buildCurrencyRepo();
      final currencyRateRepo = await _buildSeededCurrencyRateRepo({
        'goldprice': const CurrencyRateEntry(rate: 3312.5, date: '2026-06-05'),
      });
      await _pumpScreen(
        tester,
        'goldounce',
        BrowseEntryKind.unit,
        repo,
        currencyRateRepo: currencyRateRepo,
      );
      expect(find.text('Last updated'), findsOneWidget);
      expect(find.text('Jun 5, 2026'), findsOneWidget);
    });

    testWidgets('shown for a precious metal price unit directly', (
      tester,
    ) async {
      final repo = _buildCurrencyRepo();
      final currencyRateRepo = await _buildSeededCurrencyRateRepo({
        'goldprice': const CurrencyRateEntry(rate: 3312.5, date: '2026-06-05'),
      });
      await _pumpScreen(
        tester,
        'goldprice',
        BrowseEntryKind.unit,
        repo,
        currencyRateRepo: currencyRateRepo,
      );
      expect(find.text('Last updated'), findsOneWidget);
      expect(find.text('Jun 5, 2026'), findsOneWidget);
    });

    testWidgets('shows "Using built-in rates" when no rate has been fetched', (
      tester,
    ) async {
      final repo = _buildCurrencyRepo();
      await _pumpScreen(tester, 'euro', BrowseEntryKind.unit, repo);
      expect(find.text('Last updated'), findsOneWidget);
      expect(find.text('Using built-in rates'), findsOneWidget);
    });

    testWidgets('absent for a non-currency unit', (tester) async {
      final repo = _buildCurrencyRepo();
      await _pumpScreen(tester, 'meter', BrowseEntryKind.unit, repo);
      expect(find.text('Last updated'), findsNothing);
    });

    testWidgets('appears after the Value section', (tester) async {
      final repo = _buildCurrencyRepo();
      final currencyRateRepo = await _buildSeededCurrencyRateRepo({
        'euro': const CurrencyRateEntry(rate: 1.09, date: '2026-06-06'),
      });
      await _pumpScreen(
        tester,
        'euro',
        BrowseEntryKind.unit,
        repo,
        currencyRateRepo: currencyRateRepo,
      );
      final valueY = tester.getTopLeft(find.text('Value')).dy;
      final lastUpdatedY = tester.getTopLeft(find.text('Last updated')).dy;
      expect(lastUpdatedY, greaterThan(valueY));
    });
  });
}
