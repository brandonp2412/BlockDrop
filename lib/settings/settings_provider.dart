import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../game/gameplay_settings.dart';
import 'controller_bindings.dart';

enum AppThemeMode { system, light, dark, black }

enum AppStyle { classic, modern, bubbles, neon, retro }

class SettingsProvider extends ChangeNotifier {
  static const _themeKey = 'theme_mode';
  static const _styleKey = 'app_style';
  static const _localeKey = 'locale';
  static const _musicEnabledKey = 'music_enabled';
  static const _sfxEnabledKey = 'sfx_enabled';
  static const _customMusicPathKey = 'custom_music_path';
  static const _customSfxPathsKey = 'custom_sfx_paths';
  static const _highScoreKey = 'high_score';
  static const _showGhostTileKey = 'show_ghost_tile';
  static const _showOpponentBoardKey = 'show_opponent_board';
  static const _enableHoldKey = 'enable_hold';
  static const _showOnScreenControlsKey = 'show_on_screen_controls';
  static const _deviceChannel = MethodChannel('com.blockdrop.game/device');
  final Future<bool> Function() _isTelevision;

  SettingsProvider({Future<bool> Function()? isTelevision})
      : _isTelevision = isTelevision ?? _detectTelevision;
  static const _fullscreenBoardKey = 'fullscreen_board';
  static const _continueGameKey = 'continue_game';
  static const _savedGameKey = 'saved_game';
  static const _gameplayKeys = <String>{
    'rotation_mode',
    'initial_drop_speed',
    'speed_increment',
    'minimum_drop_speed',
    'maximum_level',
    'lines_per_level',
    'soft_drop_enabled',
    'swipe_up_hold_enabled',
    'hold_interaction_mode',
  };
  static const _controllerBindingsKey = 'controller_bindings';

  AppThemeMode _themeMode = AppThemeMode.system;
  AppStyle _style = AppStyle.classic;
  String? _localeCode;
  bool _musicEnabled = false;
  bool _sfxEnabled = false;
  String? _customMusicPath;
  Map<String, String> _customSfxPaths = {};
  int _highScore = 0;
  bool _showGhostTile = true;
  bool _showOpponentBoard = false;
  bool _enableHold = true;
  bool _showOnScreenControls = false;
  bool _fullscreenBoard = false;
  bool _continueGameEnabled = true;
  String? _savedGameJson;
  GameplaySettings _gameplay = GameplaySettings.defaults;
  Map<GameplayAction, LogicalKeyboardKey> _controllerBindings = Map.of(
    defaultControllerBindings,
  );

  AppThemeMode get themeMode => _themeMode;
  AppStyle get style => _style;
  String? get localeCode => _localeCode;
  Locale? get locale => switch (_localeCode) {
        'pt-PT' => const Locale('pt', 'PT'),
        'zh-Hans' => const Locale.fromSubtags(
            languageCode: 'zh',
            scriptCode: 'Hans',
          ),
        'zh-Hant' => const Locale.fromSubtags(
            languageCode: 'zh',
            scriptCode: 'Hant',
          ),
        final code? => Locale(code),
        null => null,
      };
  bool get musicEnabled => _musicEnabled;
  bool get sfxEnabled => _sfxEnabled;

  String? get customMusicPath => _customMusicPath;
  Map<String, String> get customSfxPaths => Map.unmodifiable(_customSfxPaths);
  int get highScore => _highScore;
  bool get showGhostTile => _showGhostTile;
  bool get showOpponentBoard => _showOpponentBoard;
  bool get enableHold => _enableHold;
  bool get showOnScreenControls => _showOnScreenControls;
  bool get continueGameEnabled => _continueGameEnabled;

  /// Most recently persisted solo game, if it is valid JSON.
  Map<String, dynamic>? get savedGameSnapshot {
    final encoded = _savedGameJson;
    if (encoded == null) return null;
    try {
      final decoded = jsonDecode(encoded);
      return decoded is Map<String, dynamic> ? decoded : null;
    } on FormatException {
      return null;
    }
  }

  /// Whether single-player uses the large board with overlaid game controls.
  bool get fullscreenBoard => _fullscreenBoard;

  /// Gameplay rules to use when creating the next match.
  GameplaySettings get gameplay => _gameplay.copyWith(holdEnabled: _enableHold);

  /// Current controller button assigned to each gameplay operation.
  Map<GameplayAction, LogicalKeyboardKey> get controllerBindings =>
      Map.unmodifiable(_controllerBindings);

  /// Returns the gameplay operation assigned to [key], if any.
  GameplayAction? controllerActionFor(LogicalKeyboardKey key) {
    for (final entry in _controllerBindings.entries) {
      if (entry.value == key) return entry.key;
    }
    return null;
  }

  ThemeMode get flutterThemeMode {
    switch (_themeMode) {
      case AppThemeMode.system:
        return ThemeMode.system;
      case AppThemeMode.light:
        return ThemeMode.light;
      case AppThemeMode.dark:
      case AppThemeMode.black:
        return ThemeMode.dark;
    }
  }

  bool get isBlackMode => _themeMode == AppThemeMode.black;

  Future<void> load() async {
    final prefs = await SharedPreferences.getInstance();
    final themeIndex = prefs.getInt(_themeKey) ?? 0;
    final styleIndex = prefs.getInt(_styleKey) ?? 0;
    _themeMode = AppThemeMode
        .values[themeIndex.clamp(0, AppThemeMode.values.length - 1)];
    _style = AppStyle.values[styleIndex.clamp(0, AppStyle.values.length - 1)];
    final storedLocale = prefs.getString(_localeKey);
    const supportedLocales = {
      'en',
      'th',
      'de',
      'es',
      'fr',
      'pt',
      'pt-PT',
      'pl',
      'it',
      'bn',
      'ur',
      'fa',
      'nl',
      'ja',
      'ko',
      'zh-Hans',
      'zh-Hant',
      'ru',
      'uk',
      'hi',
      'ar',
      'id',
      'ms',
      'vi',
    };
    _localeCode = switch (storedLocale == 'zh') {
      true => 'zh-Hans',
      false => supportedLocales.contains(storedLocale) ? storedLocale : null,
    };
    _musicEnabled = prefs.getBool(_musicEnabledKey) ?? false;
    _sfxEnabled = prefs.getBool(_sfxEnabledKey) ?? false;
    _customMusicPath = prefs.getString(_customMusicPathKey);
    _customSfxPaths = _decodeCustomSfxPaths(
      prefs.getString(_customSfxPathsKey),
    );
    _highScore = prefs.getInt(_highScoreKey) ?? 0;
    _showGhostTile = prefs.getBool(_showGhostTileKey) ?? true;
    _showOpponentBoard = prefs.getBool(_showOpponentBoardKey) ?? false;
    _enableHold = prefs.getBool(_enableHoldKey) ?? true;
    final savedOnScreenControls = prefs.getBool(_showOnScreenControlsKey);
    _showOnScreenControls = savedOnScreenControls ?? await _isTelevision();
    _fullscreenBoard = prefs.getBool(_fullscreenBoardKey) ?? false;
    _continueGameEnabled = prefs.getBool(_continueGameKey) ?? true;
    _savedGameJson =
        _continueGameEnabled ? prefs.getString(_savedGameKey) : null;
    _gameplay = GameplaySettings.fromMap({
      for (final key in _gameplayKeys) key: prefs.get(key),
      'hold_enabled': _enableHold,
    });
    _controllerBindings = _decodeControllerBindings(
      prefs.getStringList(_controllerBindingsKey),
    );
    notifyListeners();
  }

  static Future<bool> _detectTelevision() async {
    if (kIsWeb || !Platform.isAndroid) return false;
    try {
      return await _deviceChannel.invokeMethod<bool>('isTelevision') ?? false;
    } on PlatformException {
      return false;
    } on MissingPluginException {
      return false;
    }
  }

  Map<String, String> _decodeCustomSfxPaths(String? stored) {
    if (stored == null) return {};
    try {
      final decoded = jsonDecode(stored);
      if (decoded is! Map) return {};
      return decoded.map(
        (key, value) => MapEntry(key.toString(), value.toString()),
      );
    } on FormatException {
      return {};
    }
  }

  Map<GameplayAction, LogicalKeyboardKey> _decodeControllerBindings(
    List<String>? stored,
  ) {
    final bindings = Map<GameplayAction, LogicalKeyboardKey>.of(
      defaultControllerBindings,
    );
    if (stored == null) return bindings;
    for (final value in stored) {
      final separator = value.indexOf(':');
      if (separator < 1) continue;
      final actionName = value.substring(0, separator);
      final keyId = int.tryParse(value.substring(separator + 1));
      if (keyId == null) continue;
      final action = GameplayAction.values
          .where((candidate) => candidate.name == actionName)
          .firstOrNull;
      if (action != null) bindings[action] = LogicalKeyboardKey(keyId);
    }
    return bindings;
  }

  /// Assigns [key] to [action], swapping any conflicting assignment.
  Future<void> setControllerBinding(
    GameplayAction action,
    LogicalKeyboardKey key,
  ) async {
    final previousKey = _controllerBindings[action]!;
    final conflict = controllerActionFor(key);
    if (conflict == action) return;
    if (conflict != null) _controllerBindings[conflict] = previousKey;
    _controllerBindings[action] = key;
    notifyListeners();
    await _persistControllerBindings();
  }

  /// Restores the recommended controller layout.
  Future<void> resetControllerBindings() async {
    _controllerBindings = Map.of(defaultControllerBindings);
    notifyListeners();
    await _persistControllerBindings();
  }

  Future<void> _persistControllerBindings() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(
      _controllerBindingsKey,
      GameplayAction.values
          .map(
            (action) => '${action.name}:${_controllerBindings[action]!.keyId}',
          )
          .toList(),
    );
  }

  Future<void> setThemeMode(AppThemeMode mode) async {
    _themeMode = mode;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(_themeKey, mode.index);
  }

  Future<void> setStyle(AppStyle newStyle) async {
    _style = newStyle;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(_styleKey, newStyle.index);
  }

  Future<void> setLocaleCode(String? value) async {
    const supported = {
      'en',
      'th',
      'de',
      'es',
      'fr',
      'pt',
      'pt-PT',
      'pl',
      'it',
      'bn',
      'ur',
      'fa',
      'nl',
      'ja',
      'ko',
      'zh-Hans',
      'zh-Hant',
      'ru',
      'uk',
      'hi',
      'ar',
      'id',
      'ms',
      'vi',
    };
    _localeCode = value != null && supported.contains(value) ? value : null;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    if (_localeCode == null) {
      await prefs.remove(_localeKey);
    } else {
      await prefs.setString(_localeKey, _localeCode!);
    }
  }

  Future<void> setMusicEnabled(bool value) async {
    _musicEnabled = value;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_musicEnabledKey, value);
  }

  Future<void> setSfxEnabled(bool value) async {
    _sfxEnabled = value;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_sfxEnabledKey, value);
  }

  /// Selects and enables custom music, or restores the bundled track.
  Future<void> setCustomMusicPath(String? value) async {
    _customMusicPath = value;
    if (value != null) _musicEnabled = true;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    if (value == null) {
      await prefs.remove(_customMusicPathKey);
    } else {
      await prefs.setString(_customMusicPathKey, value);
      await prefs.setBool(_musicEnabledKey, true);
    }
  }

  /// Selects a persistent custom sound for [name], or restores its default.
  Future<void> setCustomSfxPath(String name, String? value) async {
    if (value == null) {
      _customSfxPaths.remove(name);
    } else {
      _customSfxPaths[name] = value;
    }
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_customSfxPathsKey, jsonEncode(_customSfxPaths));
  }

  Future<void> setShowGhostTile(bool value) async {
    _showGhostTile = value;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_showGhostTileKey, value);
  }

  Future<void> setShowOpponentBoard(bool value) async {
    _showOpponentBoard = value;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_showOpponentBoardKey, value);
  }

  Future<void> setEnableHold(bool value) async {
    _enableHold = value;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_enableHoldKey, value);
  }

  Future<void> setShowOnScreenControls(bool value) async {
    _showOnScreenControls = value;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_showOnScreenControlsKey, value);
  }

  /// Controls whether a solo game is persisted and restored across app restarts.
  Future<void> setContinueGameEnabled(bool value) async {
    _continueGameEnabled = value;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_continueGameKey, value);
    if (!value) {
      _savedGameJson = null;
      await prefs.remove(_savedGameKey);
    }
    notifyListeners();
  }

  /// Persists a resumable solo-game snapshot when continuation is enabled.
  Future<void> saveGameSnapshot(Map<String, Object?> snapshot) async {
    if (!_continueGameEnabled) return;
    final encoded = jsonEncode(snapshot);
    _savedGameJson = encoded;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_savedGameKey, encoded);
  }

  /// Removes any previously saved solo game.
  Future<void> clearSavedGame() async {
    _savedGameJson = null;
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_savedGameKey);
  }

  /// Enables the large board layout for single-player games.
  Future<void> setFullscreenBoard(bool value) async {
    _fullscreenBoard = value;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_fullscreenBoardKey, value);
  }

  /// Updates and persists the gameplay rules used for new solo and LAN games.
  Future<void> setGameplaySettings(GameplaySettings value) async {
    _gameplay = value;
    _enableHold = value.holdEnabled;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await Future.wait([
      prefs.setString('rotation_mode', value.rotationMode.name),
      prefs.setInt('initial_drop_speed', value.initialDropSpeed),
      prefs.setInt('speed_increment', value.speedIncrement),
      prefs.setInt('minimum_drop_speed', value.minimumDropSpeed),
      prefs.setInt('maximum_level', value.maximumLevel),
      prefs.setInt('lines_per_level', value.linesPerLevel),
      prefs.setBool('soft_drop_enabled', value.softDropEnabled),
      prefs.setBool(_enableHoldKey, value.holdEnabled),
      prefs.setBool('swipe_up_hold_enabled', value.swipeUpHoldEnabled),
      prefs.setString(
        'hold_interaction_mode',
        value.holdInteractionMode.wireName,
      ),
    ]);
  }

  Future<void> updateHighScore(int score) async {
    if (score <= _highScore) return;
    _highScore = score;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(_highScoreKey, _highScore);
  }
}
