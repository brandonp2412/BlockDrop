import 'package:block_drop/game/game_logic.dart';
import 'package:block_drop/game/gameplay_settings.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('GameplaySettings', () {
    test('rotation mode defaults safely and round trips through match rules',
        () {
      expect(GameplaySettings.defaults.rotationMode, RotationMode.modern);
      for (final value in [null, 'unknown', 1, false]) {
        expect(GameplaySettings.fromMap({'rotation_mode': value}).rotationMode,
            RotationMode.modern);
      }
      for (final mode in RotationMode.values) {
        final rules = GameplaySettings.defaults.copyWith(rotationMode: mode);
        expect(GameplaySettings.fromMap(rules.toMap()).rotationMode, mode);
        expect(rules.copyWith(linesPerLevel: 5).rotationMode, mode);
      }
    });

    test('calculates progression and clamps the configured maximum level', () {
      const rules = GameplaySettings(
        initialDropSpeed: 1000,
        speedIncrement: 100,
        maximumLevel: 3,
        linesPerLevel: 4,
      );

      expect(rules.levelForLines(0), 1);
      expect(rules.levelForLines(4), 2);
      expect(rules.levelForLines(40), 3);
      expect(rules.dropSpeedForLevel(1), 1000);
      expect(rules.dropSpeedForLevel(3), 800);
      expect(rules.dropSpeedForLevel(99), 100);
    });

    test('minimum drop speed floors the speed-up and enables instant gravity',
        () {
      const capped = GameplaySettings(
        initialDropSpeed: 500,
        speedIncrement: 100,
        minimumDropSpeed: 200,
      );
      expect(capped.dropSpeedForLevel(1), 500);
      expect(capped.dropSpeedForLevel(99), 200);

      const instant = GameplaySettings(
        initialDropSpeed: 300,
        speedIncrement: 100,
        minimumDropSpeed: 0,
      );
      expect(instant.dropSpeedForLevel(99), 0);

      // A minimum above the starting speed can never exceed it.
      expect(
        const GameplaySettings(initialDropSpeed: 400, minimumDropSpeed: 900)
            .effectiveMinimumDropSpeed,
        400,
      );
    });

    test('minimum drop speed round trips and clamps malformed input', () {
      const rules = GameplaySettings(minimumDropSpeed: 0);
      expect(GameplaySettings.fromMap(rules.toMap()).minimumDropSpeed, 0);
      expect(
        GameplaySettings.fromMap({'minimum_drop_speed': -50}).minimumDropSpeed,
        0,
      );
      expect(
        GameplaySettings.fromMap({'minimum_drop_speed': 99999})
            .minimumDropSpeed,
        2000,
      );
      expect(
        GameplaySettings.fromMap({'minimum_drop_speed': 'fast'})
            .minimumDropSpeed,
        GameplaySettings.defaults.minimumDropSpeed,
      );
    });

    test('allows effectively unlimited progression', () {
      const rules = GameplaySettings(
        maximumLevel: GameplaySettings.unlimitedLevels,
        linesPerLevel: 2,
      );

      expect(rules.levelForLines(398), 200);
    });

    test('disabled soft drop ignores player input but gravity still moves', () {
      final logic = GameLogic(
        gameplaySettings: const GameplaySettings(softDropEnabled: false),
      )..startGame();
      logic.isNewPieceGracePeriod = false;
      final startingY = logic.currentY;

      logic.softDrop();
      expect(logic.currentY, startingY);

      logic.movePieceDown();
      expect(logic.currentY, startingY + 1);
      logic.dispose();
    });

    test('new games use custom starting speed', () {
      final logic = GameLogic(
        gameplaySettings: const GameplaySettings(initialDropSpeed: 1500),
      )..startGame();

      expect(logic.dropSpeed, 1500);
      logic.dispose();
    });

    test('malformed persisted or network values fall back safely', () {
      final rules = GameplaySettings.fromMap({
        'initial_drop_speed': 'fast',
        'speed_increment': false,
        'maximum_level': <String, Object?>{},
        'lines_per_level': 'ten',
        'soft_drop_enabled': 'yes',
        'hold_enabled': 1,
        'enable_hold': false,
      });

      expect(rules.initialDropSpeed, 800);
      expect(rules.speedIncrement, 50);
      expect(rules.maximumLevel, 20);
      expect(rules.linesPerLevel, 10);
      expect(rules.softDropEnabled, true);
      expect(rules.holdEnabled, false);
    });

    test('numeric gameplay values are clamped to supported ranges', () {
      final rules = GameplaySettings.fromMap({
        'initial_drop_speed': 50,
        'speed_increment': 999,
        'maximum_level': 1000,
        'lines_per_level': 0,
      });

      expect(rules.initialDropSpeed, 200);
      expect(rules.speedIncrement, 200);
      expect(rules.maximumLevel, 100);
      expect(rules.linesPerLevel, 1);
    });
  });
}
