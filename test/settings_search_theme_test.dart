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

  for (final style in AppStyle.values) {
    testWidgets('search settings matches theme for ${style.name}', (
      tester,
    ) async {
      const scheme = ColorScheme.dark();
      final decoration = await pumpSearchDecoration(
        tester,
        style: style,
        colorScheme: scheme,
      );

      final panel = panelDecoration(style, scheme);
      final expectedSide = (panel.border! as Border).top;
      final radius = panelBorderRadius(style);

      expect(decoration.filled, isTrue);
      expect(decoration.fillColor, panel.color);

      final border = decoration.border! as OutlineInputBorder;
      final enabled = decoration.enabledBorder! as OutlineInputBorder;
      final focused = decoration.focusedBorder! as OutlineInputBorder;

      for (final inputBorder in [border, enabled, focused]) {
        expect(inputBorder.borderRadius, radius);
      }
      expect(border.borderSide, expectedSide);
      expect(enabled.borderSide, expectedSide);
      expect(
        focused.borderSide,
        expectedSide.copyWith(
          color: scheme.primary,
          width: expectedSide.width + 0.5,
        ),
      );

      expect(decoration.hintStyle?.color, scheme.onSurfaceVariant);
      expect(decoration.prefixIconColor, scheme.onSurfaceVariant);
      expect(decoration.suffixIconColor, scheme.onSurfaceVariant);
    });
  }

  for (final scheme in const [ColorScheme.light(), ColorScheme.dark()]) {
    testWidgets(
      'search settings match ${scheme.brightness.name} color scheme',
      (tester) async {
        final decoration = await pumpSearchDecoration(
          tester,
          style: AppStyle.modern,
          colorScheme: scheme,
        );
        final panel = panelDecoration(AppStyle.modern, scheme);
        expect(decoration.fillColor, panel.color);
        expect(
          (decoration.enabledBorder! as OutlineInputBorder).borderSide,
          (panel.border! as Border).top,
        );
        expect(decoration.hintStyle?.color, scheme.onSurfaceVariant);
      },
    );
  }
}
