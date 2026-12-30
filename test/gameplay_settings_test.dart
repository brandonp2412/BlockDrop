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
      expect(rules.dropSpeedForLevel(3), 382);
      expect(rules.dropSpeedForLevel(10), 4);
      expect(rules.dropSpeedForLevel(99), 0);
    });

    test('default pace follows the guideline curve and holds flat at zero', () {
      const rules = GameplaySettings();

      expect(rules.dropSpeedForLevel(1), 800);
      expect(rules.dropSpeedForLevel(2), 634);
      expect(rules.dropSpeedForLevel(15), lessThan(16));
      expect(rules.dropSpeedForLevel(20), 0);
      expect(rules.copyWith(speedIncrement: 0).dropSpeedForLevel(50), 800);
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
