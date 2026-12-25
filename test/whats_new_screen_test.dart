import 'package:block_drop/l10n/app_localizations.dart';
import 'package:block_drop/screens/whats_new_screen.dart';
import 'package:block_drop/update_notice.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Asset loads take real time, so wait for the result, not a fixed delay.
Future<void> _waitUntil(WidgetTester tester, bool Function() ready) async {
  for (var i = 0; i < 250 && !ready(); i++) {
    await tester
        .runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
    await tester.pump();
  }
}

void main() {
  // A cached load belongs to the test that started it and never completes in
  // another test's zone.
  setUp(rootBundle.clear);

  test('bundled release notes contain useful version history', () async {
    final manifest = await AssetManifest.loadFromAssetBundle(rootBundle);
    final paths = manifest
        .listAssets()
        .where((path) =>
            path.startsWith('assets/changelogs/') && path.endsWith('.txt'))
        .toList();

    expect(paths.length, greaterThanOrEqualTo(12));
    expect(paths, contains('assets/changelogs/1.0.74.txt'));
    expect(await rootBundle.loadString('assets/changelogs/1.0.74.txt'),
        contains('Multiplayer discovery'));
  });

  testWidgets('update notice switch persists its disabled state',
      (tester) async {
    SharedPreferences.setMockInitialValues({});
    const app = MaterialApp(
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: WhatsNewScreen(),
    );
    await tester.pumpWidget(app);
    await _waitUntil(
        tester, () => find.textContaining('Version ').evaluate().isNotEmpty);
    expect(find.textContaining('Version '), findsWidgets);
    expect(tester.widget<SwitchListTile>(find.byType(SwitchListTile)).value,
        isTrue);

    await tester.tap(find.text('Show update notices'));
    await tester.pumpAndSettle();
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getBool(showUpdateNoticesKey), isFalse);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpWidget(app);
    await _waitUntil(
        tester, () => find.textContaining('Version ').evaluate().isNotEmpty);
    await tester.pumpAndSettle();
    expect(tester.widget<SwitchListTile>(find.byType(SwitchListTile)).value,
        isFalse);
  });
}
