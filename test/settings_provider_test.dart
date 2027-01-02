import 'package:block_drop/settings/settings_provider.dart';
import 'package:block_drop/game/gameplay_settings.dart';
import 'package:block_drop/settings/controller_bindings.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  group('SettingsProvider', () {
    setUp(() {
      SharedPreferences.setMockInitialValues({});
    });

    test('starts with correct default values', () {
      final settings = SettingsProvider();

      expect(settings.themeMode, AppThemeMode.system);
      expect(settings.style, AppStyle.classic);
      expect(settings.localeCode, isNull);
      expect(settings.locale, isNull);
      expect(settings.musicEnabled, false);
      expect(settings.sfxEnabled, false);
      expect(settings.highScore, 0);
      expect(settings.enableHold, true);
      expect(settings.showOpponentBoard, false);
      expect(settings.showOnScreenControls, false);
      expect(settings.fullscreenBoard, false);
      expect(settings.continueGameEnabled, true);
      expect(settings.gameplay.swipeUpHoldEnabled, false);
      expect(settings.gameplay.rotationMode, RotationMode.modern);
    });

    test('updateHighScore only updates when the new score is higher', () async {
      final settings = SettingsProvider();

      await settings.updateHighScore(500);
      expect(settings.highScore, 500);

      await settings.updateHighScore(200); // lower — should be ignored
      expect(settings.highScore, 500);

      await settings.updateHighScore(500); // equal — should be ignored
      expect(settings.highScore, 500);

      await settings.updateHighScore(1000); // higher — should update
      expect(settings.highScore, 1000);
    });

    test('each AppThemeMode maps to its ThemeMode and black flag', () async {
      final settings = SettingsProvider();
      expect(settings.isBlackMode, false); // default is system

      // Black AMOLED mode piggybacks on dark theme.
      const expected = <AppThemeMode, (ThemeMode, bool)>{
        AppThemeMode.system: (ThemeMode.system, false),
        AppThemeMode.light: (ThemeMode.light, false),
        AppThemeMode.dark: (ThemeMode.dark, false),
        AppThemeMode.black: (ThemeMode.dark, true),
      };

      // Start on black so leaving it is covered too.
      for (final mode in [AppThemeMode.black, ...AppThemeMode.values]) {
        final (themeMode, isBlack) = expected[mode]!;
        await settings.setThemeMode(mode);
        expect(settings.flutterThemeMode, themeMode, reason: mode.name);
        expect(settings.isBlackMode, isBlack, reason: mode.name);
      }
    });

    test('selecting custom music enables playback and persists it', () async {
      final settings = SettingsProvider();
      var notifications = 0;
      settings.addListener(() {
        notifications++;
        expect(settings.musicEnabled, isTrue);
        expect(settings.customMusicPath, '/audio/theme.mp3');
      });

      await settings.setCustomMusicPath('/audio/theme.mp3');
      expect(notifications, 1);

      final reloaded = SettingsProvider();
      await reloaded.load();
      expect(reloaded.musicEnabled, isTrue);
      expect(reloaded.customMusicPath, '/audio/theme.mp3');

      await reloaded.setMusicEnabled(false);
      await reloaded.setCustomMusicPath(null);
      expect(reloaded.musicEnabled, isFalse);
    });

    test('persists custom music and sound-effect paths', () async {
      final settings = SettingsProvider();
      await settings.setCustomMusicPath('/audio/theme.flac');
      await settings.setCustomSfxPath('drop', '/audio/drop.wav');

      final reloaded = SettingsProvider();
      await reloaded.load();
      expect(reloaded.customMusicPath, '/audio/theme.flac');
      expect(reloaded.customSfxPaths['drop'], '/audio/drop.wav');

      await reloaded.setCustomMusicPath(null);
      await reloaded.setCustomSfxPath('drop', null);
      expect(reloaded.customMusicPath, isNull);
      expect(reloaded.customSfxPaths, isEmpty);
    });

    test('persists language override and supports system default', () async {
      final settings = SettingsProvider();

      await settings.setLocaleCode('de');
      expect(settings.localeCode, 'de');
      expect(settings.locale, const Locale('de'));

      final reloaded = SettingsProvider();
      await reloaded.load();
      expect(reloaded.localeCode, 'de');

      await reloaded.setLocaleCode(null);
      final systemDefault = SettingsProvider();
      await systemDefault.load();
      expect(systemDefault.localeCode, isNull);
      expect(systemDefault.locale, isNull);
    });

    test('persists each supported language override', () async {
      const overrides = <(String, Locale)>[
        ('pl', Locale('pl')),
        ('it', Locale('it')),
        ('bn', Locale('bn')),
        ('ur', Locale('ur')),
        ('fa', Locale('fa')),
        ('pt-PT', Locale('pt', 'PT')),
        ('ms', Locale('ms')),
        ('uk', Locale('uk')),
        ('nl', Locale('nl')),
        ('ru', Locale('ru')),
        ('hi', Locale('hi')),
        ('th', Locale('th')),
        ('vi', Locale('vi')),
        ('id', Locale('id')),
        ('ar', Locale('ar')),
      ];

      for (final (code, locale) in overrides) {
        SharedPreferences.setMockInitialValues({});
        final settings = SettingsProvider();

        await settings.setLocaleCode(code);
        expect(settings.localeCode, code, reason: code);
        expect(settings.locale, locale, reason: code);

        final reloaded = SettingsProvider();
        await reloaded.load();
        expect(reloaded.localeCode, code, reason: code);
        expect(reloaded.locale, locale, reason: code);
      }
    });

    test('ignores unsupported persisted language overrides', () async {
      SharedPreferences.setMockInitialValues({'locale': 'xx'});
      final settings = SettingsProvider();

      await settings.load();

      expect(settings.localeCode, isNull);
      expect(settings.locale, isNull);
    });

    test('persists the on-screen controls preference', () async {
      final settings = SettingsProvider();

      await settings.setShowOnScreenControls(true);
      expect(settings.showOnScreenControls, true);

      final reloadedSettings = SettingsProvider();
      await reloadedSettings.load();
      expect(reloadedSettings.showOnScreenControls, true);
    });

    test('opponent board is opt-in and preserves saved choices', () async {
      final settings = SettingsProvider();
      await settings.load();
      expect(settings.showOpponentBoard, isFalse);

      await settings.setShowOpponentBoard(true);
      final reloaded = SettingsProvider();
      await reloaded.load();
      expect(reloaded.showOpponentBoard, isTrue);

      await reloaded.setShowOpponentBoard(false);
      await settings.load();
      expect(settings.showOpponentBoard, isFalse);
    });

    test('fullscreen layout is opt-in and persists across providers', () async {
      final settings = SettingsProvider();
      await settings.load();
      expect(settings.fullscreenBoard, false);

      await settings.setFullscreenBoard(true);
      expect(settings.fullscreenBoard, true);

      final reloadedSettings = SettingsProvider();
      await reloadedSettings.load();
      expect(reloadedSettings.fullscreenBoard, true);
    });

    test('persists and clears a resumable game snapshot', () async {
      final settings = SettingsProvider();
      final snapshot = <String, Object?>{'version': 1, 'score': 321};

      await settings.saveGameSnapshot(snapshot);
      final reloaded = SettingsProvider();
      await reloaded.load();
      expect(reloaded.savedGameSnapshot?['score'], 321);

      await reloaded.setContinueGameEnabled(false);
      expect(reloaded.continueGameEnabled, false);
      expect(reloaded.savedGameSnapshot, isNull);

      final afterDisable = SettingsProvider();
      await afterDisable.load();
      expect(afterDisable.continueGameEnabled, false);
      expect(afterDisable.savedGameSnapshot, isNull);
    });

    test('persists and loads all gameplay settings', () async {
      final settings = SettingsProvider();
      const rules = GameplaySettings(
        rotationMode: RotationMode.classic,
        initialDropSpeed: 1400,
        speedIncrement: 30,
        maximumLevel: 0,
        linesPerLevel: 7,
        softDropEnabled: false,
        holdEnabled: false,
        swipeUpHoldEnabled: true,
        holdInteractionMode: HoldInteractionMode.panelOnly,
      );

      await settings.setGameplaySettings(rules);
      final reloaded = SettingsProvider();
      await reloaded.load();

      expect(reloaded.gameplay.rotationMode, RotationMode.classic);
      expect(reloaded.gameplay.initialDropSpeed, 1400);
      expect(reloaded.gameplay.speedIncrement, 30);
      expect(reloaded.gameplay.maximumLevel, 0);
      expect(reloaded.gameplay.linesPerLevel, 7);
      expect(reloaded.gameplay.softDropEnabled, false);
      expect(reloaded.enableHold, false);
      expect(reloaded.gameplay.swipeUpHoldEnabled, true);
      expect(
        reloaded.gameplay.holdInteractionMode,
        HoldInteractionMode.panelOnly,
      );
    });

    test('clamps invalid persisted gameplay values', () async {
      SharedPreferences.setMockInitialValues({
        'initial_drop_speed': -1,
        'speed_increment': 999,
        'maximum_level': 999,
        'lines_per_level': 0,
      });
      final settings = SettingsProvider();

      await settings.load();

      expect(settings.gameplay.initialDropSpeed, 200);
      expect(settings.gameplay.speedIncrement, 200);
      expect(settings.gameplay.maximumLevel, 100);
      expect(settings.gameplay.linesPerLevel, 1);
    });

    test('persists controller bindings', () async {
      final settings = SettingsProvider();

      await settings.setControllerBinding(
        GameplayAction.hardDrop,
        LogicalKeyboardKey.gameButtonRight1,
      );

      final reloadedSettings = SettingsProvider();
      await reloadedSettings.load();
      expect(
        reloadedSettings.controllerBindings[GameplayAction.hardDrop],
        LogicalKeyboardKey.gameButtonRight1,
      );
      expect(
        reloadedSettings.controllerActionFor(
          LogicalKeyboardKey.gameButtonRight1,
        ),
        GameplayAction.hardDrop,
      );
    });

    test('swaps conflicting controller bindings', () async {
      final settings = SettingsProvider();

      await settings.setControllerBinding(
        GameplayAction.hold,
        LogicalKeyboardKey.gameButtonA,
      );

      expect(
        settings.controllerBindings[GameplayAction.hold],
        LogicalKeyboardKey.gameButtonA,
      );
      expect(
        settings.controllerBindings[GameplayAction.rotateRight],
        LogicalKeyboardKey.gameButtonX,
      );
    });

    test('reset restores every default controller binding', () async {
      final settings = SettingsProvider();
      await settings.setControllerBinding(
        GameplayAction.moveLeft,
        LogicalKeyboardKey.gameButtonRight1,
      );

      await settings.resetControllerBindings();

      expect(settings.controllerBindings, defaultControllerBindings);
    });
  });
  test('Traditional Chinese locale persists with Hant script', () async {
    final settings = SettingsProvider();
    await settings.load();

    await settings.setLocaleCode('zh-Hant');
    expect(settings.localeCode, 'zh-Hant');
    expect(
      settings.locale,
      const Locale.fromSubtags(languageCode: 'zh', scriptCode: 'Hant'),
    );

    final reloaded = SettingsProvider();
    await reloaded.load();
    expect(reloaded.localeCode, 'zh-Hant');
  });

  test('legacy Chinese locale migrates to Simplified Chinese', () async {
    SharedPreferences.setMockInitialValues({'locale': 'zh'});
    final settings = SettingsProvider();
    await settings.load();

    expect(settings.localeCode, 'zh-Hans');
    expect(
      settings.locale,
      const Locale.fromSubtags(languageCode: 'zh', scriptCode: 'Hans'),
    );
  });
}
