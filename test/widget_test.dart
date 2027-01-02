import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:block_drop/main.dart';
import 'package:block_drop/settings/settings_provider.dart';

void main() {
  group('Block Drop App', () {
    setUp(() {
      SharedPreferences.setMockInitialValues({});
    });

    testWidgets('starts with zeroed HUD stats and no game-over UI', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(const BlockDropApp());

      expect(find.text('Score: 0'), findsOneWidget);
      expect(find.text('Level: 1'), findsOneWidget);
      expect(find.text('Lines: 0'), findsOneWidget);
      expect(find.text('Hold:'), findsOneWidget);
      expect(find.text('Next:'), findsOneWidget);
      expect(find.text('Game Over!'), findsNothing);
      expect(find.text('Play Again'), findsNothing);
    });

    testWidgets('language override updates the app immediately', (
      WidgetTester tester,
    ) async {
      final settings = SettingsProvider();
      await tester.pumpWidget(BlockDropApp(settings: settings));

      expect(find.text('Score: 0'), findsOneWidget);

      await settings.setLocaleCode('de');
      await tester.pump();

      expect(find.text('Punkte: 0'), findsOneWidget);
      expect(find.text('Score: 0'), findsNothing);
    });
  });
}
