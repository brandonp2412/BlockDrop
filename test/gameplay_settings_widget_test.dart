import 'package:block_drop/screens/settings_screen.dart';
import 'package:block_drop/game/gameplay_settings.dart';
import 'package:block_drop/settings/settings_provider.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  testWidgets('gameplay settings expose every configurable match rule',
      (tester) async {
    final settings = SettingsProvider();
    await tester.pumpWidget(
      MaterialApp(home: SettingsScreen(settings: settings)),
    );

    for (final label in [
      'Rotation Mode',
      'Starting Speed',
      'Speed per Level',
      'Maximum Level',
      'Lines per Level',
      'Enable Soft Drop',
      'Swipe Up to Hold',
      'Continue Saved Game',
      'Back Gesture Holds',
    ]) {
      await tester.enterText(
        find.byKey(const ValueKey('settings-search')),
        label,
      );
      await tester.pump();
      expect(find.text(label), findsNWidgets(2));
    }
  });

  testWidgets('rotation picker defaults to Modern and persists Classic',
      (tester) async {
    final settings = SettingsProvider();
    await tester.pumpWidget(
      MaterialApp(home: SettingsScreen(settings: settings)),
    );
    await tester.enterText(
        find.byKey(const ValueKey('settings-search')), 'Rotation Mode');
    await tester.pump();
    final picker = find.byKey(const Key('settingsRotationModeDropdown'));
    expect(tester.widget<DropdownButton<RotationMode>>(picker).value,
        RotationMode.modern);
    await tester.tap(picker);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Classic').last);
    await tester.pumpAndSettle();
    final reloaded = SettingsProvider();
    await reloaded.load();
    expect(reloaded.gameplay.rotationMode, RotationMode.classic);
    expect(tester.widget<DropdownButton<RotationMode>>(picker).value,
        RotationMode.classic);
  });

  testWidgets('language picker exposes and persists explicit locale override',
      (tester) async {
    final settings = SettingsProvider();
    await tester.pumpWidget(
      MaterialApp(home: SettingsScreen(settings: settings)),
    );

    final languageDropdown = find.byKey(const Key('settingsLanguageDropdown'));
    await tester.scrollUntilVisible(
      languageDropdown,
      120,
      scrollable: find.byType(Scrollable).first,
    );
    await Scrollable.ensureVisible(
      tester.element(languageDropdown),
      alignment: 0.5,
    );
    await tester.pumpAndSettle();
    await tester.tap(languageDropdown);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Deutsch').last);
    await tester.pump();

    expect(settings.localeCode, 'de');
  });

  testWidgets('language picker exposes Italian', (tester) async {
    final settings = SettingsProvider();
    await tester.pumpWidget(
      MaterialApp(home: SettingsScreen(settings: settings)),
    );

    final languageDropdown = find.byKey(const Key('settingsLanguageDropdown'));
    await tester.scrollUntilVisible(
      languageDropdown,
      120,
      scrollable: find.byType(Scrollable).first,
    );
    await Scrollable.ensureVisible(
      tester.element(languageDropdown),
      alignment: 0.5,
    );
    await tester.pumpAndSettle();
    await tester.tap(languageDropdown);
    await tester.pumpAndSettle();

    await tester.scrollUntilVisible(
      find.text('Italiano'),
      120,
      scrollable: find.byType(Scrollable).last,
    );
    expect(find.text('Italiano'), findsOneWidget);
  });

  testWidgets('language picker exposes Bengali', (tester) async {
    final settings = SettingsProvider();
    await tester.pumpWidget(
      MaterialApp(home: SettingsScreen(settings: settings)),
    );

    final languageDropdown = find.byKey(const Key('settingsLanguageDropdown'));
    await tester.scrollUntilVisible(
      languageDropdown,
      120,
      scrollable: find.byType(Scrollable).first,
    );
    await Scrollable.ensureVisible(
      tester.element(languageDropdown),
      alignment: 0.5,
    );
    await tester.pumpAndSettle();
    await tester.tap(languageDropdown);
    await tester.pumpAndSettle();

    await tester.scrollUntilVisible(
      find.text('বাংলা'),
      120,
      scrollable: find.byType(Scrollable).last,
    );
    expect(find.text('বাংলা'), findsOneWidget);
  });

  testWidgets('language picker exposes Urdu', (tester) async {
    final settings = SettingsProvider();
    await tester.pumpWidget(
      MaterialApp(home: SettingsScreen(settings: settings)),
    );

    final languageDropdown = find.byKey(const Key('settingsLanguageDropdown'));
    await tester.scrollUntilVisible(
      languageDropdown,
      120,
      scrollable: find.byType(Scrollable).first,
    );
    await Scrollable.ensureVisible(
      tester.element(languageDropdown),
      alignment: 0.5,
    );
    await tester.pumpAndSettle();
    await tester.tap(languageDropdown);
    await tester.pumpAndSettle();

    await tester.scrollUntilVisible(
      find.text('اردو'),
      120,
      scrollable: find.byType(Scrollable).last,
    );
    expect(find.text('اردو'), findsOneWidget);
  });

  testWidgets('language picker exposes Persian', (tester) async {
    final settings = SettingsProvider();
    await tester.pumpWidget(
      MaterialApp(home: SettingsScreen(settings: settings)),
    );

    final languageDropdown = find.byKey(const Key('settingsLanguageDropdown'));
    await tester.scrollUntilVisible(
      languageDropdown,
      120,
      scrollable: find.byType(Scrollable).first,
    );
    await Scrollable.ensureVisible(
      tester.element(languageDropdown),
      alignment: 0.5,
    );
    await tester.pumpAndSettle();
    await tester.tap(languageDropdown);
    await tester.pumpAndSettle();

    await tester.scrollUntilVisible(
      find.text('فارسی'),
      120,
      scrollable: find.byType(Scrollable).last,
    );
    expect(find.text('فارسی'), findsOneWidget);
  });

  testWidgets('language picker exposes European Portuguese', (tester) async {
    final settings = SettingsProvider();
    await tester.pumpWidget(
      MaterialApp(home: SettingsScreen(settings: settings)),
    );

    final languageDropdown = find.byKey(const Key('settingsLanguageDropdown'));
    await tester.scrollUntilVisible(
      languageDropdown,
      120,
      scrollable: find.byType(Scrollable).first,
    );
    await Scrollable.ensureVisible(
      tester.element(languageDropdown),
      alignment: 0.5,
    );
    await tester.pumpAndSettle();
    await tester.tap(languageDropdown);
    await tester.pumpAndSettle();

    await tester.scrollUntilVisible(
      find.text('Português (Portugal)'),
      120,
      scrollable: find.byType(Scrollable).last,
    );
    expect(find.text('Português (Portugal)'), findsOneWidget);
  });

  testWidgets('language picker exposes Malay', (tester) async {
    final settings = SettingsProvider();
    await tester.pumpWidget(
      MaterialApp(home: SettingsScreen(settings: settings)),
    );

    final languageDropdown = find.byKey(const Key('settingsLanguageDropdown'));
    await tester.scrollUntilVisible(
      languageDropdown,
      120,
      scrollable: find.byType(Scrollable).first,
    );
    await Scrollable.ensureVisible(
      tester.element(languageDropdown),
      alignment: 0.5,
    );
    await tester.pumpAndSettle();
    await tester.tap(languageDropdown);
    await tester.pumpAndSettle();

    await tester.scrollUntilVisible(
      find.text('Bahasa Melayu'),
      120,
      scrollable: find.byType(Scrollable).last,
    );
    expect(find.text('Bahasa Melayu'), findsOneWidget);
  });

  testWidgets('language picker exposes Ukrainian', (tester) async {
    final settings = SettingsProvider();
    await tester.pumpWidget(
      MaterialApp(home: SettingsScreen(settings: settings)),
    );

    final languageDropdown = find.byKey(const Key('settingsLanguageDropdown'));
    await tester.scrollUntilVisible(
      languageDropdown,
      120,
      scrollable: find.byType(Scrollable).first,
    );
    await Scrollable.ensureVisible(
      tester.element(languageDropdown),
      alignment: 0.5,
    );
    await tester.pumpAndSettle();
    await tester.tap(languageDropdown);
    await tester.pumpAndSettle();

    await tester.scrollUntilVisible(
      find.text('Українська'),
      120,
      scrollable: find.byType(Scrollable).last,
    );
    expect(find.text('Українська'), findsOneWidget);
  });

  testWidgets('language picker exposes Dutch', (tester) async {
    final settings = SettingsProvider();
    await tester.pumpWidget(
      MaterialApp(home: SettingsScreen(settings: settings)),
    );

    final languageDropdown = find.byKey(const Key('settingsLanguageDropdown'));
    await tester.scrollUntilVisible(
      languageDropdown,
      120,
      scrollable: find.byType(Scrollable).first,
    );
    await Scrollable.ensureVisible(
      tester.element(languageDropdown),
      alignment: 0.5,
    );
    await tester.pumpAndSettle();
    await tester.tap(languageDropdown);
    await tester.pumpAndSettle();

    await tester.scrollUntilVisible(
      find.text('Nederlands'),
      120,
      scrollable: find.byType(Scrollable).last,
    );
    expect(find.text('Nederlands'), findsOneWidget);
  });

  testWidgets('language picker exposes Traditional Chinese', (tester) async {
    final settings = SettingsProvider();
    await tester.pumpWidget(
      MaterialApp(home: SettingsScreen(settings: settings)),
    );

    final languageDropdown = find.byKey(const Key('settingsLanguageDropdown'));
    await tester.scrollUntilVisible(
      languageDropdown,
      120,
      scrollable: find.byType(Scrollable).first,
    );
    await Scrollable.ensureVisible(
      tester.element(languageDropdown),
      alignment: 0.5,
    );
    await tester.pumpAndSettle();
    await tester.tap(languageDropdown);
    await tester.pumpAndSettle();

    await tester.scrollUntilVisible(
      find.text('中文（简体）'),
      120,
      scrollable: find.byType(Scrollable).last,
    );
    expect(find.text('中文（简体）'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('中文（繁體）'),
      120,
      scrollable: find.byType(Scrollable).last,
    );
    expect(find.text('中文（繁體）'), findsOneWidget);
  });

  testWidgets('maximum level picker offers unlimited progression',
      (tester) async {
    final settings = SettingsProvider();
    await tester.pumpWidget(
      MaterialApp(home: SettingsScreen(settings: settings)),
    );

    await tester.scrollUntilVisible(
      find.text('Maximum Level'),
      120,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.ensureVisible(find.text('20'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('20'));
    await tester.pumpAndSettle();

    expect(
        find.text('Choose 0 for unlimited level progression.'), findsOneWidget);
  });

  testWidgets('custom music controls stay inside a narrow settings card', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final settings = SettingsProvider();
    await settings.setCustomMusicPath('/tmp/custom-track.mp3');
    await tester.pumpWidget(
      MaterialApp(home: SettingsScreen(settings: settings)),
    );
    await tester.pump();

    final restore = find.byTooltip('Restore default');
    final choose = find.byTooltip('Choose audio file');
    final musicSwitch = find.byKey(const Key('settingsMusicSwitch'));

    expect(restore, findsOneWidget);
    expect(choose, findsOneWidget);
    expect(musicSwitch, findsOneWidget);
    expect(
        tester.getCenter(restore).dy, closeTo(tester.getCenter(choose).dy, 1));
    expect(
      tester.getCenter(choose).dy,
      closeTo(tester.getCenter(musicSwitch).dy, 1),
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('settings search finds controller and local multiplayer aliases',
      (tester) async {
    final settings = SettingsProvider();
    await tester.pumpWidget(
      MaterialApp(home: SettingsScreen(settings: settings)),
    );
    final search = find.byKey(const ValueKey('settings-search'));

    for (final query in ['keybinds', 'remap controls']) {
      await tester.enterText(search, query);
      await tester.pump();
      expect(find.text('Controller'), findsOneWidget, reason: query);
      expect(find.text('Multiplayer'), findsNothing);
      expect(find.text('Play on LAN'), findsNothing);
    }
    for (final query in ['Wi-Fi multiplayer', 'local match']) {
      await tester.enterText(search, query);
      await tester.pump();
      expect(find.text('Play on LAN'), findsOneWidget, reason: query);
      expect(find.text('Controller'), findsNothing);
    }
  });

  testWidgets('multiplayer sits directly below game settings', (tester) async {
    final settings = SettingsProvider();
    await tester.pumpWidget(
      MaterialApp(
        home: SettingsScreen(settings: settings, onRestart: () {}),
      ),
    );

    final gameY = tester.getTopLeft(find.text('Game')).dy;
    final multiplayerY = tester.getTopLeft(find.text('Multiplayer')).dy;
    final playOnLanY = tester.getTopLeft(find.text('Play on LAN')).dy;
    final soundY = tester.getTopLeft(find.text('Sound')).dy;

    expect(gameY, lessThan(multiplayerY));
    expect(multiplayerY, lessThan(playOnLanY));
    expect(playOnLanY, lessThan(soundY));
  });

  testWidgets('settings labels wrap and stay aligned on narrow screens',
      (tester) async {
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final settings = SettingsProvider();
    await tester.pumpWidget(
      MaterialApp(home: SettingsScreen(settings: settings)),
    );

    await tester.enterText(
      find.byKey(const ValueKey('settings-search')),
      'continue saved game',
    );
    await tester.pump();

    final labelFinder = find.text('Continue Saved Game').last;
    final label = tester.widget<Text>(labelFinder);
    final toggle = find.byType(Switch);
    expect(label.maxLines, isNull);
    expect(label.overflow, isNull);
    expect(tester.getCenter(labelFinder).dy,
        closeTo(tester.getCenter(toggle).dy, 1));
    expect(tester.takeException(), isNull);
  });
}
