import 'dart:math' show pow;

import '../constants/game_constants.dart';

/// Selects modern SRS or Classic rotation geometry.
enum RotationMode {
  /// Uses SRS wall kicks and rotates toward the tapped half of the board.
  modern,

  /// Uses Classic rotation without kicks and clockwise board taps.
  classic;

  /// Parses preferences and match rules, defaulting older clients to modern.
  static RotationMode fromWireName(Object? value) =>
      value == 'classic' ? classic : modern;
}

/// Controls whether hold is available only from its panel or also via back.
enum HoldInteractionMode {
  panelOnly,
  panelAndBackGesture;

  /// Stable representation used by preferences and multiplayer messages.
  String get wireName => switch (this) {
        panelOnly => 'panel_only',
        panelAndBackGesture => 'panel_and_back',
      };

  /// Parses persisted and network values with a backwards-compatible default.
  static HoldInteractionMode fromWireName(Object? value) => switch (value) {
        'panel_only' => panelOnly,
        _ => panelAndBackGesture,
      };
}

/// Rules that determine the pace and available controls for a match.
class GameplaySettings {
  /// Sentinel used by [maximumLevel] to represent no level cap.
  static const int unlimitedLevels = 0;

  /// Default rules used when no saved or network configuration is available.
  static const defaults = GameplaySettings();

  /// Delay in milliseconds between automatic downward movements at level one.
  final int initialDropSpeed;

  /// Milliseconds removed from the automatic drop delay at each new level.
  final int speedIncrement;

  /// Highest attainable level, or [unlimitedLevels] for no cap.
  final int maximumLevel;

  /// Number of cleared lines required for each level increase.
  final int linesPerLevel;

  /// Whether manual downward movement and swipe hard-drop are enabled.
  final bool softDropEnabled;

  /// Whether pieces can be stored and swapped.
  final bool holdEnabled;

  /// Whether an upward playfield swipe (and Android TV D-pad up) invokes hold.
  final bool swipeUpHoldEnabled;

  /// Surfaces that invoke hold when [holdEnabled] is true.
  final HoldInteractionMode holdInteractionMode;

  /// Rotation geometry and wall kicks used by the match.
  final RotationMode rotationMode;

  const GameplaySettings({
    this.rotationMode = RotationMode.modern,
    this.initialDropSpeed = GameConstants.initialDropSpeed,
    this.speedIncrement = GameConstants.speedIncrement,
    this.maximumLevel = 20,
    this.linesPerLevel = GameConstants.linesPerLevel,
    this.softDropEnabled = true,
    this.holdEnabled = true,
    this.swipeUpHoldEnabled = false,
    this.holdInteractionMode = HoldInteractionMode.panelAndBackGesture,
  });

  /// Returns the level for [clearedLines], respecting [maximumLevel].
  int levelForLines(int clearedLines) {
    final uncappedLevel = clearedLines ~/ linesPerLevel + 1;
    return maximumLevel == unlimitedLevels
        ? uncappedLevel
        : uncappedLevel.clamp(1, maximumLevel);
  }

  /// Returns the automatic drop delay in milliseconds for [level].
  ///
  /// The shape follows the Tetris Worlds guideline gravity curve rescaled so
  /// level one equals [initialDropSpeed]; past the curve's reach it floors at
  /// instant gravity (0), where pieces snap to the stack instead of fall.
  int dropSpeedForLevel(int level) {
    // Guideline seconds-per-row shape: (0.8 - (level-1)*0.007)^(level-1).
    // Source: https://harddrop.com/wiki/Tetris_Worlds#Gravity
    final double base = 0.8 - 0.007 * (level - 1);
    if (base <= 0) return 0;

    // speedIncrement 50 reproduces the guideline curve exactly; 0 holds the
    // level-one speed and higher values steepen the escalation exponent.
    final double steepness = speedIncrement / 50;
    final num scaled = initialDropSpeed * pow(base, (level - 1) * steepness);
    return scaled.round().clamp(0, initialDropSpeed);
  }

  /// Creates rules from persisted or network values, safely clamping bad input.
  factory GameplaySettings.fromMap(Map<String, Object?> values) {
    int integer(String key, int fallback, int min, int max) {
      final value = values[key];
      return value is num ? value.toInt().clamp(min, max) : fallback;
    }

    bool boolean(String key, bool fallback) {
      final value = values[key];
      return value is bool ? value : fallback;
    }

    final holdEnabled = values['hold_enabled'] is bool
        ? values['hold_enabled']! as bool
        : boolean('enable_hold', true);

    return GameplaySettings(
      rotationMode: RotationMode.fromWireName(values['rotation_mode']),
      initialDropSpeed: integer('initial_drop_speed', 800, 200, 2000),
      speedIncrement: integer('speed_increment', 50, 0, 200),
      maximumLevel: integer('maximum_level', 20, 0, 100),
      linesPerLevel: integer('lines_per_level', 10, 1, 50),
      softDropEnabled: boolean('soft_drop_enabled', true),
      holdEnabled: holdEnabled,
      swipeUpHoldEnabled: boolean('swipe_up_hold_enabled', false),
      holdInteractionMode: HoldInteractionMode.fromWireName(
        values['hold_interaction_mode'],
      ),
    );
  }

  /// Encodes the rules for preferences or a multiplayer payload.
  Map<String, Object> toMap() => {
        'rotation_mode': rotationMode.name,
        'initial_drop_speed': initialDropSpeed,
        'speed_increment': speedIncrement,
        'maximum_level': maximumLevel,
        'lines_per_level': linesPerLevel,
        'soft_drop_enabled': softDropEnabled,
        'hold_enabled': holdEnabled,
        'swipe_up_hold_enabled': swipeUpHoldEnabled,
        'hold_interaction_mode': holdInteractionMode.wireName,
      };

  /// Returns a copy with selected values replaced.
  GameplaySettings copyWith({
    RotationMode? rotationMode,
    int? initialDropSpeed,
    int? speedIncrement,
    int? maximumLevel,
    int? linesPerLevel,
    bool? softDropEnabled,
    bool? holdEnabled,
    bool? swipeUpHoldEnabled,
    HoldInteractionMode? holdInteractionMode,
  }) =>
      GameplaySettings(
        rotationMode: rotationMode ?? this.rotationMode,
        initialDropSpeed: initialDropSpeed ?? this.initialDropSpeed,
        speedIncrement: speedIncrement ?? this.speedIncrement,
        maximumLevel: maximumLevel ?? this.maximumLevel,
        linesPerLevel: linesPerLevel ?? this.linesPerLevel,
        softDropEnabled: softDropEnabled ?? this.softDropEnabled,
        holdEnabled: holdEnabled ?? this.holdEnabled,
        swipeUpHoldEnabled: swipeUpHoldEnabled ?? this.swipeUpHoldEnabled,
        holdInteractionMode: holdInteractionMode ?? this.holdInteractionMode,
      );
}
