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

      await settings.updateHighScore(1000); // higher — should update
      expect(settings.highScore, 1000);
    });

    test(
      'updateHighScore does not update when score equals current high score',
      () async {
        final settings = SettingsProvider();

        await settings.updateHighScore(300);
        expect(settings.highScore, 300);

        await settings.updateHighScore(
          300,
        ); // equal — should not trigger notify
        expect(settings.highScore, 300);
      },
    );

    test('isBlackMode is true only for AppThemeMode.black', () async {
      final settings = SettingsProvider();

      expect(settings.isBlackMode, false); // default is system

      await settings.setThemeMode(AppThemeMode.black);
      expect(settings.isBlackMode, true);

      await settings.setThemeMode(AppThemeMode.dark);
      expect(settings.isBlackMode, false);

      await settings.setThemeMode(AppThemeMode.light);
      expect(settings.isBlackMode, false);

      await settings.setThemeMode(AppThemeMode.system);
      expect(settings.isBlackMode, false);
    });

    test(
      'flutterThemeMode maps each AppThemeMode to the correct ThemeMode',
      () async {
        final settings = SettingsProvider();

        await settings.setThemeMode(AppThemeMode.system);
        expect(settings.flutterThemeMode, ThemeMode.system);

        await settings.setThemeMode(AppThemeMode.light);
        expect(settings.flutterThemeMode, ThemeMode.light);

        await settings.setThemeMode(AppThemeMode.dark);
        expect(settings.flutterThemeMode, ThemeMode.dark);

        // Black AMOLED mode piggybacks on dark theme
        await settings.setThemeMode(AppThemeMode.black);
        expect(settings.flutterThemeMode, ThemeMode.dark);
      },
    );

    test('setMusicEnabled and setSfxEnabled update in-memory state', () async {
      final settings = SettingsProvider();

      expect(settings.musicEnabled, false);
      expect(settings.sfxEnabled, false);

      await settings.setMusicEnabled(true);
      expect(settings.musicEnabled, true);

      await settings.setSfxEnabled(true);
      expect(settings.sfxEnabled, true);

      await settings.setMusicEnabled(false);
      expect(settings.musicEnabled, false);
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

    test('setStyle updates the current style', () async {
      final settings = SettingsProvider();

      expect(settings.style, AppStyle.classic);

      await settings.setStyle(AppStyle.neon);
      expect(settings.style, AppStyle.neon);

      await settings.setStyle(AppStyle.retro);
      expect(settings.style, AppStyle.retro);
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

    test('persists Polish language override', () async {
      final settings = SettingsProvider();

      await settings.setLocaleCode('pl');
      expect(settings.localeCode, 'pl');
      expect(settings.locale, const Locale('pl'));

      final reloaded = SettingsProvider();
      await reloaded.load();
      expect(reloaded.localeCode, 'pl');
      expect(reloaded.locale, const Locale('pl'));
    });

    test('persists Italian language override', () async {
      final settings = SettingsProvider();

      await settings.setLocaleCode('it');
      expect(settings.localeCode, 'it');
      expect(settings.locale, const Locale('it'));

      final reloaded = SettingsProvider();
      await reloaded.load();
      expect(reloaded.localeCode, 'it');
      expect(reloaded.locale, const Locale('it'));
    });

    test('persists Bengali language override', () async {
      final settings = SettingsProvider();

      await settings.setLocaleCode('bn');
      expect(settings.localeCode, 'bn');
      expect(settings.locale, const Locale('bn'));

      final reloaded = SettingsProvider();
      await reloaded.load();
      expect(reloaded.localeCode, 'bn');
      expect(reloaded.locale, const Locale('bn'));
    });

    test('persists Urdu language override', () async {
      final settings = SettingsProvider();

      await settings.setLocaleCode('ur');
      expect(settings.localeCode, 'ur');
      expect(settings.locale, const Locale('ur'));

      final reloaded = SettingsProvider();
      await reloaded.load();
      expect(reloaded.localeCode, 'ur');
      expect(reloaded.locale, const Locale('ur'));
    });

    test('persists Persian language override', () async {
      final settings = SettingsProvider();

      await settings.setLocaleCode('fa');
      expect(settings.localeCode, 'fa');
      expect(settings.locale, const Locale('fa'));

      final reloaded = SettingsProvider();
      await reloaded.load();
      expect(reloaded.localeCode, 'fa');
      expect(reloaded.locale, const Locale('fa'));
    });

    test('persists European Portuguese language override', () async {
      final settings = SettingsProvider();

      await settings.setLocaleCode('pt-PT');
      expect(settings.localeCode, 'pt-PT');
      expect(settings.locale, const Locale('pt', 'PT'));

      final reloaded = SettingsProvider();
      await reloaded.load();
      expect(reloaded.localeCode, 'pt-PT');
      expect(reloaded.locale, const Locale('pt', 'PT'));
    });

    test('persists Malay language override', () async {
      final settings = SettingsProvider();

      await settings.setLocaleCode('ms');
      expect(settings.localeCode, 'ms');
      expect(settings.locale, const Locale('ms'));

      final reloaded = SettingsProvider();
      await reloaded.load();
      expect(reloaded.localeCode, 'ms');
      expect(reloaded.locale, const Locale('ms'));
    });

    test('persists Ukrainian language override', () async {
      final settings = SettingsProvider();

      await settings.setLocaleCode('uk');
      expect(settings.localeCode, 'uk');
      expect(settings.locale, const Locale('uk'));

      final reloaded = SettingsProvider();
      await reloaded.load();
      expect(reloaded.localeCode, 'uk');
      expect(reloaded.locale, const Locale('uk'));
    });

    test('persists Dutch language override', () async {
      final settings = SettingsProvider();

      await settings.setLocaleCode('nl');
      expect(settings.localeCode, 'nl');
      expect(settings.locale, const Locale('nl'));

      final reloaded = SettingsProvider();
      await reloaded.load();
      expect(reloaded.localeCode, 'nl');
      expect(reloaded.locale, const Locale('nl'));
    });

    test('persists Russian language override', () async {
      final settings = SettingsProvider();

      await settings.setLocaleCode('ru');
      expect(settings.localeCode, 'ru');
      expect(settings.locale, const Locale('ru'));

      final reloaded = SettingsProvider();
      await reloaded.load();
      expect(reloaded.localeCode, 'ru');
      expect(reloaded.locale, const Locale('ru'));
    });

    test('persists Hindi language override', () async {
      final settings = SettingsProvider();

      await settings.setLocaleCode('hi');
      expect(settings.localeCode, 'hi');
      expect(settings.locale, const Locale('hi'));

      final reloaded = SettingsProvider();
      await reloaded.load();
      expect(reloaded.localeCode, 'hi');
      expect(reloaded.locale, const Locale('hi'));
    });

    test('persists Thai language override', () async {
      final settings = SettingsProvider();

      await settings.setLocaleCode('th');
      expect(settings.localeCode, 'th');
      expect(settings.locale, const Locale('th'));

      final reloaded = SettingsProvider();
      await reloaded.load();
      expect(reloaded.localeCode, 'th');
      expect(reloaded.locale, const Locale('th'));
    });

    test('persists Vietnamese language override', () async {
      final settings = SettingsProvider();

      await settings.setLocaleCode('vi');
      expect(settings.localeCode, 'vi');
      expect(settings.locale, const Locale('vi'));

      final reloaded = SettingsProvider();
      await reloaded.load();
      expect(reloaded.localeCode, 'vi');
      expect(reloaded.locale, const Locale('vi'));
    });

    test('persists Indonesian language override', () async {
      final settings = SettingsProvider();

      await settings.setLocaleCode('id');
      expect(settings.localeCode, 'id');
      expect(settings.locale, const Locale('id'));

      final reloaded = SettingsProvider();
      await reloaded.load();
      expect(reloaded.localeCode, 'id');
      expect(reloaded.locale, const Locale('id'));
    });

    test('persists Arabic language override', () async {
      final settings = SettingsProvider();
      await settings.setLocaleCode('ar');
      expect(settings.localeCode, 'ar');
      expect(settings.locale, const Locale('ar'));

      final reloaded = SettingsProvider();
      await reloaded.load();
      expect(reloaded.localeCode, 'ar');
      expect(reloaded.locale, const Locale('ar'));
    });

    test('ignores unsupported persisted language overrides', () async {
      SharedPreferences.setMockInitialValues({'locale': 'xx'});
      final settings = SettingsProvider();

      await settings.load();

      expect(settings.localeCode, isNull);
      expect(settings.locale, isNull);
    });

    test('setEnableHold updates the current hold preference', () async {
      final settings = SettingsProvider();

      expect(settings.enableHold, true);

      await settings.setEnableHold(false);
      expect(settings.enableHold, false);

      await settings.setEnableHold(true);
      expect(settings.enableHold, true);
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
