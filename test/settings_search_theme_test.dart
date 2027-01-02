import 'package:block_drop/screens/settings_screen.dart';
import 'package:block_drop/settings/settings_provider.dart';
import 'package:block_drop/widgets/game_decorations.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  Future<InputDecoration> pumpSearchDecoration(
    WidgetTester tester, {
    required AppStyle style,
    required ColorScheme colorScheme,
  }) async {
    final settings = SettingsProvider();
    await settings.setStyle(style);
    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData(colorScheme: colorScheme, useMaterial3: true),
        home: SettingsScreen(settings: settings),
      ),
    );
    final field = tester.widget<TextField>(
      find.byKey(const ValueKey('settings-search')),
    );
    return field.decoration!;
  }

  testWidgets('search settings follow the panel fill and border colours', (
    tester,
  ) async {
    // Every style on a dark scheme, plus the modern style on each brightness.
    final cases = [
      for (final style in AppStyle.values) (style, const ColorScheme.dark()),
      for (final scheme in const [ColorScheme.light(), ColorScheme.dark()])
        (AppStyle.modern, scheme),
    ];

    for (final (style, scheme) in cases) {
      final reason = '${style.name} / ${scheme.brightness.name}';
      // Start each case from a fresh tree so no theme change is mid-animation.
      await tester.pumpWidget(const SizedBox.shrink());
      final decoration = await pumpSearchDecoration(
        tester,
        style: style,
        colorScheme: scheme,
      );

      final panel = panelDecoration(style, scheme);
      final expectedSide = (panel.border! as Border).top;

      expect(decoration.fillColor, panel.color, reason: reason);
      expect(
        (decoration.border! as OutlineInputBorder).borderSide,
        expectedSide,
        reason: reason,
      );
      expect(
        (decoration.enabledBorder! as OutlineInputBorder).borderSide,
        expectedSide,
        reason: reason,
      );
    }
  });
}
