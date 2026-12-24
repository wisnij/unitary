import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';

import 'package:unitary/core/domain/models/unit_repository_provider.dart';
import 'package:unitary/features/currency/data/currency_rate_repository.dart';
import 'package:unitary/features/currency/domain/currency_service.dart';
import 'package:unitary/features/currency/presentation/currency_refresh_button.dart';
import 'package:unitary/features/currency/state/currency_provider.dart';
import 'package:unitary/features/settings/models/user_settings.dart';
import 'package:unitary/features/settings/presentation/settings_screen.dart';
import 'package:unitary/features/settings/state/settings_provider.dart';
import 'package:unitary/shared/readable_width.dart';

import '../../../helpers/repository_overrides.dart';

void main() {
  late TestRepositories repos;

  setUp(() async {
    repos = await TestRepositories.create();
  });

  Widget buildApp() {
    return ProviderScope(
      overrides: repos.overrides,
      child: const MaterialApp(home: SettingsScreen()),
    );
  }

  group('SettingsScreen', () {
    testWidgets('wraps content in the shared ReadableWidth cap', (
      tester,
    ) async {
      await tester.pumpWidget(buildApp());
      expect(find.byType(ReadableWidth), findsOneWidget);
    });

    testWidgets('renders all settings sections', (tester) async {
      await tester.pumpWidget(buildApp());
      expect(find.text('Settings'), findsOneWidget); // AppBar title.
      expect(find.text('Display'), findsOneWidget);
      expect(find.text('Appearance'), findsOneWidget);
      expect(find.text('Freeform behavior'), findsOneWidget);
      expect(find.text('About'), findsNothing);
    });

    testWidgets('renders precision dropdown with default value', (
      tester,
    ) async {
      await tester.pumpWidget(buildApp());
      expect(find.text('Decimal precision'), findsOneWidget);
      // Default precision is 8.
      expect(find.text('8'), findsOneWidget);
    });

    testWidgets('changing precision updates provider state', (tester) async {
      await tester.pumpWidget(buildApp());

      // Tap the precision dropdown.
      await tester.tap(find.text('8'));
      await tester.pumpAndSettle();

      // Select 4.
      await tester.tap(find.text('4').last);
      await tester.pumpAndSettle();

      // Verify state updated.
      final container = ProviderScope.containerOf(
        tester.element(find.byType(SettingsScreen)),
      );
      expect(container.read(settingsProvider).precision, 4);
    });

    testWidgets('renders notation dropdown with default value', (tester) async {
      await tester.pumpWidget(buildApp());
      expect(find.text('Number notation'), findsOneWidget);
      expect(find.text('Automatic'), findsOneWidget);
    });

    testWidgets('changing notation updates provider state', (tester) async {
      await tester.pumpWidget(buildApp());

      // Tap the notation dropdown.
      await tester.tap(find.text('Automatic'));
      await tester.pumpAndSettle();

      // Select Scientific.
      await tester.tap(find.text('Scientific').last);
      await tester.pumpAndSettle();

      final container = ProviderScope.containerOf(
        tester.element(find.byType(SettingsScreen)),
      );
      expect(container.read(settingsProvider).notation, Notation.scientific);
    });

    testWidgets('appearance section shows three theme radio options', (
      tester,
    ) async {
      await tester.pumpWidget(buildApp());
      expect(find.text('Use system theme'), findsOneWidget);
      expect(find.text('Dark mode'), findsOneWidget);
      expect(find.text('Light mode'), findsOneWidget);
    });

    testWidgets('selecting dark mode radio updates themeMode', (
      tester,
    ) async {
      await tester.pumpWidget(buildApp());

      await tester.tap(find.text('Dark mode'));
      await tester.pumpAndSettle();

      final container = ProviderScope.containerOf(
        tester.element(find.byType(SettingsScreen)),
      );
      expect(container.read(settingsProvider).themeMode, ThemePreference.dark);
    });

    testWidgets('selecting light mode radio updates themeMode', (
      tester,
    ) async {
      await tester.pumpWidget(buildApp());

      await tester.tap(find.text('Light mode'));
      await tester.pumpAndSettle();

      final container = ProviderScope.containerOf(
        tester.element(find.byType(SettingsScreen)),
      );
      expect(container.read(settingsProvider).themeMode, ThemePreference.light);
    });

    testWidgets('selecting system theme radio updates themeMode', (
      tester,
    ) async {
      // Start with dark mode set.
      repos = await TestRepositories.create(
        initialPrefs: {'themeMode': 'dark'},
      );
      await tester.pumpWidget(buildApp());

      await tester.tap(find.text('Use system theme'));
      await tester.pumpAndSettle();

      final container = ProviderScope.containerOf(
        tester.element(find.byType(SettingsScreen)),
      );
      expect(
        container.read(settingsProvider).themeMode,
        ThemePreference.system,
      );
    });

    testWidgets('evaluation mode selection works', (tester) async {
      await tester.pumpWidget(buildApp());

      // Default is real-time.
      expect(find.text('Real-time'), findsOneWidget);
      expect(find.text('On submit'), findsOneWidget);

      // Select on-submit.
      await tester.tap(find.text('On submit'));
      await tester.pumpAndSettle();

      final container = ProviderScope.containerOf(
        tester.element(find.byType(SettingsScreen)),
      );
      expect(
        container.read(settingsProvider).evaluationMode,
        EvaluationMode.onSubmit,
      );
    });
  });

  group('SettingsScreen — automatic rate updates', () {
    final switchTile = find.widgetWithText(
      SwitchListTile,
      'Auto-refresh on startup',
    );

    /// Pumps the screen with a rate service that counts its requests, and
    /// scrolls the switch into view.
    Future<int Function()> pumpWithFetchCounter(WidgetTester tester) async {
      var fetchCount = 0;
      final client = MockClient((_) async {
        fetchCount++;
        return http.Response('[]', 200);
      });
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            ...repos.overrides,
            currencyServiceProvider.overrideWith(
              (ref) => CurrencyService(
                repo: ref.watch(unitRepositoryProvider),
                rateRepo: ref.watch(currencyRateRepositoryProvider),
                client: client,
              ),
            ),
          ],
          child: const MaterialApp(home: SettingsScreen()),
        ),
      );
      await tester.scrollUntilVisible(switchTile, 200);
      await tester.pumpAndSettle();
      return () => fetchCount;
    }

    bool switchValue(WidgetTester tester) =>
        tester.widget<SwitchListTile>(switchTile).value;

    testWidgets('switch is on by default and says when updates happen', (
      tester,
    ) async {
      await pumpWithFetchCounter(tester);
      expect(switchValue(tester), isTrue);
      expect(
        find.text('If rates are more than a day old'),
        findsOneWidget,
      );
    });

    testWidgets('tapping the switch turns the setting off and saves it', (
      tester,
    ) async {
      await pumpWithFetchCounter(tester);
      await tester.tap(switchTile);
      await tester.pumpAndSettle();

      expect(switchValue(tester), isFalse);
      expect(repos.settings.load().autoUpdateRates, isFalse);
    });

    testWidgets('turning the setting on does not fetch stale rates', (
      tester,
    ) async {
      repos = await TestRepositories.create(
        initialPrefs: {'autoUpdateRates': false},
      );
      await repos.currencyRate.save(
        CurrencyRates(
          updatedAt: DateTime.now().toUtc().subtract(const Duration(days: 30)),
          rates: {},
        ),
      );
      final fetchCount = await pumpWithFetchCounter(tester);
      expect(switchValue(tester), isFalse);

      await tester.tap(switchTile);
      await tester.pumpAndSettle();

      expect(switchValue(tester), isTrue);
      expect(repos.settings.load().autoUpdateRates, isTrue);
      expect(fetchCount(), 0);
    });

    testWidgets('refresh button stays enabled with the setting off', (
      tester,
    ) async {
      repos = await TestRepositories.create(
        initialPrefs: {'autoUpdateRates': false},
      );
      await pumpWithFetchCounter(tester);

      final button = tester.widget<IconButton>(
        find.descendant(
          of: find.byType(CurrencyRefreshButton),
          matching: find.byType(IconButton),
        ),
      );
      expect(button.onPressed, isNotNull);
    });
  });
}
