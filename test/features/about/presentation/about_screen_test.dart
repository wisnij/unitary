import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:unitary/features/about/presentation/about_screen.dart';
import 'package:unitary/features/about/presentation/license_screen.dart';
import 'package:unitary/features/about/presentation/privacy_screen.dart';
import 'package:unitary/features/about/state/build_metadata_provider.dart';
import 'package:unitary/shared/utils/copy_to_clipboard.dart';
import 'package:url_launcher_platform_interface/link.dart';
import 'package:url_launcher_platform_interface/url_launcher_platform_interface.dart';

import '../../../helpers/pump_app.dart';
import '../../../helpers/repository_overrides.dart';

/// Fake [UrlLauncherPlatform] that records launched URLs.
class FakeUrlLauncher extends UrlLauncherPlatform {
  final List<String> launchedUrls = [];

  @override
  LinkDelegate? get linkDelegate => null;

  @override
  Future<bool> launchUrl(String url, LaunchOptions options) async {
    launchedUrls.add(url);
    return true;
  }
}

/// Fake [UrlLauncherPlatform] whose launches always fail.
class ThrowingUrlLauncher extends UrlLauncherPlatform {
  @override
  LinkDelegate? get linkDelegate => null;

  @override
  Future<bool> launchUrl(String url, LaunchOptions options) async {
    throw Exception('no browser');
  }
}

void main() {
  late TestRepositories repos;
  late FakeUrlLauncher fakeUrlLauncher;

  setUp(() async {
    repos = await TestRepositories.create();
    PackageInfo.setMockInitialValues(
      appName: 'unitary',
      packageName: 'dev.wisnij.unitary',
      version: '1.2.3',
      buildNumber: '',
      buildSignature: '',
    );
    fakeUrlLauncher = FakeUrlLauncher();
    UrlLauncherPlatform.instance = fakeUrlLauncher;
  });

  Future<void> pumpAbout(
    WidgetTester tester, {
    String? buildMetadata,
    bool systemConfirmsCopies = false,
  }) {
    return pumpApp(
      tester,
      const AboutScreen(),
      repos: repos,
      overrides: [
        if (buildMetadata != null)
          buildMetadataProvider.overrideWithValue(buildMetadata),
        systemConfirmsCopyProvider.overrideWithValue(systemConfirmsCopies),
      ],
    );
  }

  // Returns the first semantics node exposing a custom action with [label].
  SemanticsNode? findCustomActionNode(WidgetTester tester, String label) {
    SemanticsNode? result;
    bool visit(SemanticsNode node) {
      if (result != null) {
        return false;
      }
      final ids = node.getSemanticsData().customSemanticsActionIds;
      if (ids != null) {
        for (final id in ids) {
          if (CustomSemanticsAction.getAction(id)?.label == label) {
            result = node;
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
    return result;
  }

  group('AboutScreen', () {
    testWidgets('renders app bar with title "About"', (tester) async {
      await pumpAbout(tester);
      expect(find.text('About'), findsOneWidget);
    });

    testWidgets('shows Version tile with app version', (tester) async {
      await pumpAbout(tester);
      await tester.pump(); // Allow FutureProvider to resolve.

      expect(find.text('Version'), findsOneWidget);
      expect(find.text('1.2.3'), findsOneWidget);
    });

    testWidgets('long-pressing Version tile shows copy confirmation', (
      tester,
    ) async {
      await pumpAbout(tester);
      await tester.pump();

      await tester.longPress(find.widgetWithText(ListTile, 'Version'));
      await tester.pump();

      expect(find.textContaining('Copied:'), findsOneWidget);
    });

    testWidgets('a copy shows no snackbar when the system confirms it', (
      tester,
    ) async {
      final copied = <String?>[];
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        (call) async {
          if (call.method == 'Clipboard.setData') {
            copied.add((call.arguments as Map)['text'] as String?);
          }
          return null;
        },
      );
      addTearDown(
        () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          SystemChannels.platform,
          null,
        ),
      );
      await pumpAbout(tester, systemConfirmsCopies: true);
      await tester.pump();

      await tester.longPress(find.widgetWithText(ListTile, 'Version'));
      await tester.pump();

      expect(copied, ['1.2.3']);
      expect(find.byType(SnackBar), findsNothing);
    });

    testWidgets('long-pressing Build tile shows copy confirmation', (
      tester,
    ) async {
      await pumpAbout(tester, buildMetadata: '20260315-abc1234');
      await tester.pump();

      await tester.longPress(find.widgetWithText(ListTile, 'Build'));
      await tester.pump();

      expect(find.textContaining('Copied:'), findsOneWidget);
    });

    testWidgets('copy tiles expose labeled custom semantics actions', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      await pumpAbout(tester, buildMetadata: '20260315-abc1234');
      await tester.pump();

      // Both copyable tiles expose their action in the semantics tree.
      expect(findCustomActionNode(tester, 'Copy version'), isNotNull);
      expect(findCustomActionNode(tester, 'Copy build'), isNotNull);

      handle.dispose();
    });

    testWidgets('invoking the Copy version action shows the confirmation', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      await pumpAbout(tester);
      await tester.pump();

      final node = findCustomActionNode(tester, 'Copy version');
      expect(node, isNotNull);

      final actionId = CustomSemanticsAction.getIdentifier(
        const CustomSemanticsAction(label: 'Copy version'),
      );
      node!.owner!.performAction(
        node.id,
        SemanticsAction.customAction,
        actionId,
      );
      await tester.pump();

      expect(find.textContaining('Copied:'), findsOneWidget);

      handle.dispose();
    });

    testWidgets('Build tile is hidden when buildMetadata is empty', (
      tester,
    ) async {
      // buildMetadata defaults to '' in tests (no BUILD_METADATA dart-define).
      await pumpAbout(tester);
      await tester.pumpAndSettle();

      expect(find.text('Build'), findsNothing);
    });

    testWidgets('License terms tile shows GNU AGPL 3.0 subtitle', (
      tester,
    ) async {
      await pumpAbout(tester);
      expect(find.text('License terms'), findsOneWidget);
      expect(find.text('GNU AGPL 3.0'), findsOneWidget);
    });

    testWidgets('tapping License terms navigates to LicenseScreen', (
      tester,
    ) async {
      await pumpAbout(tester);

      await tester.tap(find.text('License terms'));
      await tester.pumpAndSettle();

      expect(find.byType(LicenseScreen), findsOneWidget);
    });

    testWidgets('Privacy policy tile is present', (tester) async {
      await pumpAbout(tester);

      expect(find.text('Privacy policy'), findsOneWidget);
    });

    testWidgets('tapping Privacy policy navigates to PrivacyScreen', (
      tester,
    ) async {
      await pumpAbout(tester);

      await tester.tap(find.text('Privacy policy'));
      await tester.pumpAndSettle();

      expect(find.byType(PrivacyScreen), findsOneWidget);
    });

    testWidgets('Project home tile shows the site URL', (tester) async {
      await pumpAbout(tester);
      expect(find.text('Project home'), findsOneWidget);
      expect(find.text('https://unitary.wisnij.dev/'), findsOneWidget);
    });

    testWidgets('tapping Project home launches the site URL', (tester) async {
      await pumpAbout(tester);

      await tester.tap(find.text('Project home'));
      await tester.pumpAndSettle();

      expect(fakeUrlLauncher.launchedUrls, ['https://unitary.wisnij.dev/']);
    });

    testWidgets('Source code tile shows the repository URL', (tester) async {
      await pumpAbout(tester);
      expect(find.text('Source code'), findsOneWidget);
      expect(find.text('https://github.com/wisnij/unitary'), findsOneWidget);
    });

    testWidgets('tapping Source code launches the repository URL', (
      tester,
    ) async {
      await pumpAbout(tester);

      await tester.ensureVisible(find.text('Source code'));
      await tester.tap(find.text('Source code'));
      await tester.pumpAndSettle();

      expect(fakeUrlLauncher.launchedUrls, [
        'https://github.com/wisnij/unitary',
      ]);
    });

    testWidgets('entries appear in order', (tester) async {
      await pumpAbout(tester, buildMetadata: 'build');

      final titles = tester
          .widgetList<ListTile>(find.byType(ListTile))
          .map((tile) => (tile.title as Text?)?.data)
          .toList();

      expect(titles, [
        'Project home',
        'Source code',
        'Privacy policy',
        'License terms',
        'Version',
        'Build',
      ]);
    });

    for (final entry in ['Project home', 'Source code']) {
      testWidgets('a failed $entry launch does not crash', (tester) async {
        UrlLauncherPlatform.instance = ThrowingUrlLauncher();
        await pumpAbout(tester);

        await tester.ensureVisible(find.text(entry));
        await tester.tap(find.text(entry));
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
        expect(find.text(entry), findsOneWidget);
      });
    }
  });
}
