import 'dart:async';
import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../audio/audio_service.dart';
import '../constants/game_constants.dart';
import '../models/tetromino.dart';
import 'gameplay_settings.dart';
import 'classic_rotation.dart';

class GameLogic extends ChangeNotifier {
  /// Source of upcoming tetrominoes for this game.
  final TetrominoBag pieceBag;
  AudioService? audioService;
  bool enableHold;
  GameplaySettings gameplaySettings;

  /// Called after lines are cleared (multiplayer: send garbage to opponent).
  /// Set by the multiplayer game screen; null in solo play (zero overhead).
  void Function(int linesCleared, bool wasTSpin)? onLinesCleared;
  late List<List<Color?>> board;
  Timer? gameTimer;
  Timer? _lockDelayTimer;
  Duration _remainingLockDelay = Duration.zero;
  DateTime? _lockDelayDeadline;

  /// True when a pending lock delay was interrupted by [pauseGame].
  bool _lockDelayPaused = false;

  /// Delay between a piece touching the stack and becoming fixed in place.
  final Duration lockDelay;

  /// Whether the current grounded piece is waiting to lock.
  bool get isLockDelayActive =>
      _lockDelayTimer != null || _remainingLockDelay > Duration.zero;

  int _lockDelayResetCount = 0;

  Tetromino? currentPiece;
  int currentX = 0;
  int currentY = 0;
  int currentRotation = 0;

  Tetromino? nextPiece;

  Tetromino? heldPiece;
  bool canHold = true; // Prevents holding multiple times per piece

  bool isGameRunning = false;
  bool isGameOver = false;
  bool isPaused = false;
  bool practiceMode = false;
  bool isSlamming = false; // Track if piece is currently slamming down
  bool isNewPieceGracePeriod =
      false; // Prevent immediate input after new piece spawns
  Timer? gracePeriodTimer;
  int score = 0;
  int level = 1;
  int linesCleared = 0;

  /// Consecutive piece placements that have cleared at least one line.
  int lineClearStreak = 0;

  int dropSpeed = GameConstants.initialDropSpeed;

  int lastScoreDelta = 0;
  String clearBonusLabel = '';

  bool _lastMoveWasRotation = false;
  bool _pendingTSpin = false;
  bool _spawnAfterClear = false;
  int _pendingGarbageLines = 0;

  List<int> clearingLines = [];
  bool isAnimatingClear = false;
  Timer? clearAnimationTimer;

  List<Map<String, dynamic>> trailBlocks = [];
  bool isAnimatingTrail = false;
  Timer? trailAnimationTimer;

  /// Creates game state, optionally using deterministic pieces and lock timing.
  GameLogic({
    TetrominoBag? pieceBag,
    bool? enableHold,
    this.lockDelay = GameConstants.lockDelay,
    GameplaySettings gameplaySettings = GameplaySettings.defaults,
  })  : pieceBag = pieceBag ?? TetrominoBag(),
        gameplaySettings = gameplaySettings,
        enableHold = enableHold ?? gameplaySettings.holdEnabled {
    initializeBoard();
  }

  void initializeBoard() {
    board = List.generate(
      GameConstants.boardHeight + GameConstants.previewRows,
      (index) => List.generate(GameConstants.boardWidth, (index) => null),
    );
  }

  /// Whether the current solo state can be safely persisted and restored.
  bool get canSaveSnapshot =>
      isGameRunning &&
      !isGameOver &&
      !practiceMode &&
      !isAnimatingClear &&
      !isSlamming &&
      currentPiece != null;

  /// Encodes the stable portion of a solo game as JSON-compatible values.
  Map<String, Object?> createSnapshot() {
    if (!canSaveSnapshot) {
      throw StateError('Current game state cannot be saved');
    }
    return {
      'version': 1,
      'board': board
          .map((row) => row.map((cell) => cell?.toARGB32()).toList())
          .toList(),
      'current_piece': _pieceToSnapshot(currentPiece),
      'next_piece': _pieceToSnapshot(nextPiece),
      'held_piece': _pieceToSnapshot(heldPiece),
      'current_x': currentX,
      'current_y': currentY,
      'current_rotation': currentRotation,
      'score': score,
      'level': level,
      'lines_cleared': linesCleared,
      'line_clear_streak': lineClearStreak,
      'drop_speed': dropSpeed,
      'can_hold': canHold,
    };
  }

  Map<String, Object?>? _pieceToSnapshot(Tetromino? piece) => piece == null
      ? null
      : {
          'shape': piece.shape,
          'color': piece.color.toARGB32(),
        };

  Tetromino? _pieceFromSnapshot(Object? value) {
    if (value == null) return null;
    if (value is! Map) throw const FormatException('Invalid piece');
    final rawShape = value['shape'];
    final rawColor = value['color'];
    if (rawShape is! List || rawColor is! num) {
      throw const FormatException('Invalid piece');
    }
    final shape = rawShape.map((row) {
      if (row is! List) throw const FormatException('Invalid piece shape');
      return row.map((cell) {
        if (cell is! num || (cell != 0 && cell != 1)) {
          throw const FormatException('Invalid piece cell');
        }
        return cell.toInt();
      }).toList();
    }).toList();
    if (shape.isEmpty || shape.any((row) => row.isEmpty)) {
      throw const FormatException('Invalid piece shape');
    }
    return Tetromino(shape: shape, color: Color(rawColor.toInt()));
  }

  int _snapshotInt(Map<String, dynamic> snapshot, String key) {
    final value = snapshot[key];
    if (value is! num) throw FormatException('Invalid $key');
    return value.toInt();
  }

  /// Restores a previously saved solo game. Invalid snapshots are rejected.
  bool restoreSnapshot(Map<String, dynamic> snapshot) {
    try {
      if (snapshot['version'] != 1) return false;
      final rawBoard = snapshot['board'];
      if (rawBoard is! List ||
          rawBoard.length !=
              GameConstants.boardHeight + GameConstants.previewRows) {
        return false;
      }
      final restoredBoard = rawBoard.map((rawRow) {
        if (rawRow is! List || rawRow.length != GameConstants.boardWidth) {
          throw const FormatException('Invalid board row');
        }
        return rawRow.map<Color?>((cell) {
          if (cell == null) return null;
          if (cell is! num) throw const FormatException('Invalid board cell');
          return Color(cell.toInt());
        }).toList();
      }).toList();

      final restoredCurrent = _pieceFromSnapshot(snapshot['current_piece']);
      final restoredNext = _pieceFromSnapshot(snapshot['next_piece']);
      final restoredHeld = _pieceFromSnapshot(snapshot['held_piece']);
      if (restoredCurrent == null || restoredNext == null) return false;

      gameTimer?.cancel();
      clearAnimationTimer?.cancel();
      trailAnimationTimer?.cancel();
      gracePeriodTimer?.cancel();
      _cancelLockDelay();

      board = restoredBoard;
      currentPiece = restoredCurrent;
      nextPiece = restoredNext;
      heldPiece = restoredHeld;
      currentX = _snapshotInt(snapshot, 'current_x');
      currentY = _snapshotInt(snapshot, 'current_y');
      currentRotation = snapshot['current_rotation'] is num
          ? (snapshot['current_rotation']! as num).toInt() % 4
          : 0;
      score = _snapshotInt(snapshot, 'score').clamp(0, 1 << 31);
      level = _snapshotInt(snapshot, 'level').clamp(1, 1000000);
      linesCleared = _snapshotInt(snapshot, 'lines_cleared').clamp(0, 1 << 31);
      lineClearStreak =
          _snapshotInt(snapshot, 'line_clear_streak').clamp(0, 1 << 20);
      dropSpeed = _snapshotInt(snapshot, 'drop_speed').clamp(0, 10000);
      canHold =
          snapshot['can_hold'] is bool ? snapshot['can_hold']! as bool : true;

      practiceMode = false;
      isGameRunning = true;
      isGameOver = false;
      isPaused = false;
      isSlamming = false;
      isAnimatingClear = false;
      isAnimatingTrail = false;
      clearingLines = [];
      trailBlocks = [];
      _spawnAfterClear = false;
      _pendingGarbageLines = 0;
      _pendingTSpin = false;
      _lastMoveWasRotation = false;
      _lockDelayResetCount = 0;
      pieceBag.reset();

      if (!canPlacePiece(currentX, currentY, currentPiece!)) return false;
      _startNewPieceGracePeriod();
      startGameTimer();
      notifyListeners();
      return true;
    } on FormatException {
      return false;
    } on RangeError {
      return false;
    }
  }

  void startGame({int? practiceLevel}) {
    gameTimer?.cancel();
    gameTimer = null;
    clearAnimationTimer?.cancel();
    clearAnimationTimer = null;
    trailAnimationTimer?.cancel();
    trailAnimationTimer = null;
    gracePeriodTimer?.cancel();
    gracePeriodTimer = null;
    _cancelLockDelay();

    practiceMode = practiceLevel != null;
    isGameRunning = true;
    isGameOver = false;
    isPaused = false;
    isSlamming = false;
    isAnimatingClear = false;
    isAnimatingTrail = false;
    isNewPieceGracePeriod = false;
    clearingLines = [];
    trailBlocks = [];
    score = 0;
    level = practiceLevel ?? 1;
    linesCleared = 0;
    lineClearStreak = 0;
    dropSpeed = practiceLevel != null
        ? gameplaySettings.dropSpeedForLevel(practiceLevel)
        : gameplaySettings.initialDropSpeed;
    heldPiece = null;
    canHold = true;
    lastScoreDelta = 0;
    clearBonusLabel = '';
    _lastMoveWasRotation = false;
    _pendingTSpin = false;
    _spawnAfterClear = false;
    _pendingGarbageLines = 0;

    pieceBag.reset();
    initializeBoard();
    spawnNewPiece();
    startGameTimer();
    notifyListeners();
  }

  void startGameTimer() {
    if (dropSpeed < _instantGravityTick.inMilliseconds) {
      // Drop intervals faster than one frame are indistinguishable from
      // snapping and would storm the timer queue, so run them as instant
      // gravity (20G) instead of a sub-frame periodic timer. The lock delay
      // still gives the player time to slide the piece into place.
      gameTimer = Timer.periodic(_instantGravityTick, (timer) {
        if (isGameRunning && !isGameOver && !isPaused) _applyInstantGravity();
      });
      return;
    }
    gameTimer = Timer.periodic(Duration(milliseconds: dropSpeed), (timer) {
      if (isGameRunning && !isGameOver && !isPaused) {
        movePieceDown();
      }
    });
  }

  /// Frame cadence used while instant gravity is active, so the piece keeps
  /// snapping down after horizontal moves without pinning the event loop.
  static const Duration _instantGravityTick = Duration(milliseconds: 16);

  /// Drops the current piece straight to the bottom, then arms the lock delay.
  void _applyInstantGravity() {
    if (isAnimatingClear || isNewPieceGracePeriod) return;
    final piece = currentPiece;
    if (piece == null) return;

    var moved = false;
    while (canPlacePiece(currentX, currentY + 1, piece)) {
      currentY++;
      moved = true;
    }
    if (moved) {
      _lastMoveWasRotation = false;
      notifyListeners();
    }
    _updateLockDelayAfterAction(resetWhenGrounded: false);
  }

  void pauseGame() {
    if (isGameRunning && !isGameOver && !isPaused) {
      isPaused = true;
      gameTimer?.cancel();
      gameTimer = null;
      clearAnimationTimer?.cancel();
      clearAnimationTimer = null;
      trailAnimationTimer?.cancel();
      trailAnimationTimer = null;
      gracePeriodTimer?.cancel();
      gracePeriodTimer = null;
      _pauseLockDelay();

      notifyListeners();
    }
  }

  void resumeGame() {
    if (isGameRunning && !isGameOver && isPaused) {
      isPaused = false;

      startGameTimer();

      if (isAnimatingClear && clearAnimationTimer == null) {
        _startClearAnimation();
      }

      if (isAnimatingTrail && trailAnimationTimer == null) {
        _startTrailAnimation();
      }

      if (isNewPieceGracePeriod && gracePeriodTimer == null) {
        _startNewPieceGracePeriod();
      }

      _resumeLockDelay();

      notifyListeners();
    }
  }

  void spawnNewPiece() {
    _cancelLockDelay();
    _lockDelayResetCount = 0;
    nextPiece ??= pieceBag.next();

    currentPiece = _spawnOrientation(nextPiece!);
    nextPiece = _spawnOrientation(pieceBag.next());
    currentX = gameplaySettings.rotationMode == RotationMode.classic
        ? GameConstants.boardWidth ~/ 2 +
            ClassicRotation.trimOffset(currentPiece!, 0).$1
        : GameConstants.boardWidth ~/ 2 - 1;
    currentY = GameConstants.previewRows;
    currentRotation = 0;

    isSlamming = false;

    // Start grace period to prevent immediate input
    _startNewPieceGracePeriod();

    if (!canPlacePiece(currentX, currentY, currentPiece!)) {
      isGameOver = true;
      isGameRunning = false;
      gameTimer?.cancel();
      audioService?.playGameOver();
      notifyListeners();
    }
  }

  bool canPlacePiece(int x, int y, Tetromino piece) {
    for (int row = 0; row < piece.shape.length; row++) {
      for (int col = 0; col < piece.shape[row].length; col++) {
        if (piece.shape[row][col] == 1) {
          int newX = x + col;
          int newY = y + row;

          if (newX < 0 ||
              newX >= GameConstants.boardWidth ||
              newY >= GameConstants.boardHeight + GameConstants.previewRows) {
            return false;
          }

          if (newY >= 0 && board[newY][newX] != null) {
            return false;
          }
        }
      }
    }
    return true;
  }

  void placePiece() {
    if (currentPiece == null) return;

    _cancelLockDelay();

    // Detect T-spin before the piece is placed on the board
    _pendingTSpin = _isTSpin();

    for (int row = 0; row < currentPiece!.shape.length; row++) {
      for (int col = 0; col < currentPiece!.shape[row].length; col++) {
        if (currentPiece!.shape[row][col] == 1) {
          int newX = currentX + col;
          int newY = currentY + row;

          if (newY >= 0 &&
              newY < GameConstants.boardHeight + GameConstants.previewRows &&
              newX >= 0 &&
              newX < GameConstants.boardWidth) {
            board[newY][newX] = currentPiece!.color;
          }
        }
      }
    }

    _lastMoveWasRotation = false;
    clearLines();
    canHold = true; // Allow holding the next piece
    if (isAnimatingClear) {
      _spawnAfterClear = true;
    } else {
      spawnNewPiece();
    }
  }

  void clearLines() {
    if (isAnimatingClear) return; // Don't clear lines while animating

    List<int> fullLines = [];

    for (int row = GameConstants.boardHeight + GameConstants.previewRows - 1;
        row >= GameConstants.previewRows;
        row--) {
      bool isLineFull = true;
      for (int col = 0; col < GameConstants.boardWidth; col++) {
        if (board[row][col] == null) {
          isLineFull = false;
          break;
        }
      }

      if (isLineFull) {
        fullLines.add(row);
      }
    }

    if (fullLines.isEmpty) {
      if (lineClearStreak != 0) {
        lineClearStreak = 0;
        notifyListeners();
      }
      return;
    }

    lineClearStreak++;

    clearingLines = fullLines;
    isAnimatingClear = true;

    audioService?.playClear(fullLines.length);

    gameTimer?.cancel();

    _startClearAnimation();
  }

  void _startClearAnimation() {
    clearAnimationTimer = Timer(const Duration(milliseconds: 350), () {
      _completeClearAnimation();
    });

    notifyListeners();
  }

  void _completeClearAnimation() {
    final int clearedLinesCount = clearingLines.length;
    final bool wasTSpin = _pendingTSpin;
    _pendingTSpin = false;

    for (int row in clearingLines.reversed) {
      board.removeAt(row);
      board.insert(
        GameConstants.previewRows,
        List.generate(GameConstants.boardWidth, (index) => null),
      );
    }

    // Calculate score using falling-block game multipliers
    int delta;
    String label;
    if (wasTSpin) {
      final int idx = clearedLinesCount.clamp(
        0,
        GameConstants.tSpinScores.length - 1,
      );
      delta = GameConstants.tSpinScores[idx] * level;
      label = GameConstants.tSpinLabels[idx];
    } else if (clearedLinesCount > 0) {
      final int idx = clearedLinesCount.clamp(
        0,
        GameConstants.lineClearScores.length - 1,
      );
      delta = GameConstants.lineClearScores[idx] * level;
      label = GameConstants.lineClearLabels[idx];
    } else {
      delta = 0;
      label = '';
    }

    final isPerfectClear = board
        .skip(GameConstants.previewRows)
        .every((row) => row.every((cell) => cell == null));
    if (isPerfectClear) {
      final perfectClearIndex = clearedLinesCount.clamp(
        0,
        GameConstants.perfectClearScores.length - 1,
      );
      delta += GameConstants.perfectClearScores[perfectClearIndex] * level;
      label = 'PERFECT CLEAR!';
    }

    linesCleared += clearedLinesCount;
    if (!practiceMode) {
      score += delta;
      lastScoreDelta = delta;
      clearBonusLabel = label;

      final int oldLevel = level;
      level = gameplaySettings.levelForLines(linesCleared);
      if (level > oldLevel) audioService?.playLevelUp();
      dropSpeed = gameplaySettings.dropSpeedForLevel(level);
    }

    clearingLines.clear();
    isAnimatingClear = false;
    clearAnimationTimer?.cancel();
    clearAnimationTimer = null;

    if (_spawnAfterClear) {
      _spawnAfterClear = false;
      spawnNewPiece();
    }
    if (_pendingGarbageLines > 0) {
      final pendingGarbageLines = _pendingGarbageLines;
      _pendingGarbageLines = 0;
      if (!isGameOver) receiveGarbage(pendingGarbageLines);
    }
    if (isGameRunning && !isGameOver && !isPaused) {
      startGameTimer();
    }
    notifyListeners();

    // Multiplayer hook – only non-null when in a multiplayer game
    onLinesCleared?.call(clearedLinesCount, wasTSpin);
  }

  /// Returns true if the current placement qualifies as a T-spin.
  bool _isTSpin() {
    if (!_lastMoveWasRotation) return false;
    if (currentPiece == null) return false;
    if (!_isPieceTType()) return false;

    // Find the center of the T piece (the cell with 2+ orthogonal filled neighbors).
    final shape = currentPiece!.shape;
    int centerRow = -1;
    int centerCol = -1;
    outer:
    for (int r = 0; r < shape.length; r++) {
      for (int c = 0; c < shape[r].length; c++) {
        if (shape[r][c] != 1) continue;
        int neighbors = 0;
        if (r > 0 && shape[r - 1][c] == 1) neighbors++;
        if (r < shape.length - 1 && shape[r + 1][c] == 1) neighbors++;
        if (c > 0 && shape[r][c - 1] == 1) neighbors++;
        if (c < shape[r].length - 1 && shape[r][c + 1] == 1) neighbors++;
        if (neighbors >= 2) {
          centerRow = r;
          centerCol = c;
          break outer;
        }
      }
    }
    if (centerRow == -1) return false;

    final int boardRow = currentY + centerRow;
    final int boardCol = currentX + centerCol;

    // Count occupied diagonal corners (out-of-bounds counts as occupied).
    int occupiedCorners = 0;
    for (final dr in [-1, 1]) {
      for (final dc in [-1, 1]) {
        final r = boardRow + dr;
        final c = boardCol + dc;
        if (r < 0 ||
            r >= GameConstants.boardHeight + GameConstants.previewRows ||
            c < 0 ||
            c >= GameConstants.boardWidth ||
            board[r][c] != null) {
          occupiedCorners++;
        }
      }
    }
    return occupiedCorners >= 3;
  }

  bool _isPieceTType() {
    if (currentPiece == null) return false;
    // T piece is always purple — check by color.
    return currentPiece!.color == const Color(0xFF9C27B0) ||
        currentPiece!.color == Colors.purple;
  }

  /// Call this from the screen after reading clearBonusLabel / lastScoreDelta.
  void consumeClearBonus() {
    clearBonusLabel = '';
    lastScoreDelta = 0;
  }

  void movePieceDown() {
    // Prevent movement while a line clear is resolving or during spawn grace.
    if (isAnimatingClear || isNewPieceGracePeriod) return;

    if (canPlacePiece(currentX, currentY + 1, currentPiece!)) {
      currentY++;
      _lastMoveWasRotation = false;
      _updateLockDelayAfterAction(resetWhenGrounded: false);
      notifyListeners();
    } else {
      _startLockDelay();
    }
  }

  /// Moves the piece down from player input when soft drop is enabled.
  void softDrop() {
    if (gameplaySettings.softDropEnabled) movePieceDown();
  }

  void movePieceLeft() {
    // Prevent horizontal movement during slam or line-clear animation.
    if (isSlamming || isAnimatingClear) return;

    if (canPlacePiece(currentX - 1, currentY, currentPiece!)) {
      currentX--;
      _lastMoveWasRotation = false;
      _updateLockDelayAfterAction(resetWhenGrounded: true);
      audioService?.playMove();
      notifyListeners();
    }
  }

  void movePieceRight() {
    // Prevent horizontal movement during slam or line-clear animation.
    if (isSlamming || isAnimatingClear) return;

    if (canPlacePiece(currentX + 1, currentY, currentPiece!)) {
      currentX++;
      _lastMoveWasRotation = false;
      _updateLockDelayAfterAction(resetWhenGrounded: true);
      audioService?.playMove();
      notifyListeners();
    }
  }

  void rotatePiece() {
    rotatePieceRight();
  }

  void rotatePieceRight() {
    _rotate(clockwise: true);
  }

  void rotatePieceLeft() {
    _rotate(clockwise: false);
  }

  void _rotate({required bool clockwise}) {
    if (currentPiece == null || isAnimatingClear) return;
    final piece = currentPiece!;
    if (_isOPiece(piece)) return;
    if (gameplaySettings.rotationMode == RotationMode.classic) {
      _rotateClassic(piece, clockwise: clockwise);
      return;
    }
    final nextRotation = (currentRotation + (clockwise ? 1 : 3)) % 4;
    final rotatedPiece = clockwise ? piece.rotateRight() : piece.rotateLeft();
    final oldTrim = _srsTrimOffset(piece, currentRotation);
    final newTrim = _srsTrimOffset(piece, nextRotation);
    final fixedOriginX = currentX - oldTrim.$1;
    final fixedOriginY = currentY - oldTrim.$2;

    // SRS kick data: https://harddrop.com/wiki/SRS
    for (final kick in _wallKicks(piece, currentRotation, nextRotation)) {
      final testX = fixedOriginX + newTrim.$1 + kick.$1;
      final testY = fixedOriginY + newTrim.$2 - kick.$2;
      if (canPlacePiece(testX, testY, rotatedPiece)) {
        currentPiece = rotatedPiece;
        currentX = testX;
        currentY = testY;
        currentRotation = nextRotation;
        _lastMoveWasRotation = true;
        _updateLockDelayAfterAction(resetWhenGrounded: true);
        audioService?.playRotate();
        notifyListeners();
        return;
      }
    }
  }

  void _rotateClassic(Tetromino piece, {required bool clockwise}) {
    final nextRotation = (currentRotation + (clockwise ? 1 : 3)) % 4;
    final rotatedPiece = ClassicRotation.pieceAt(piece, nextRotation);
    final oldOffset = ClassicRotation.trimOffset(piece, currentRotation);
    final newOffset = ClassicRotation.trimOffset(piece, nextRotation);
    final testX = currentX + newOffset.$1 - oldOffset.$1;
    final testY = currentY + newOffset.$2 - oldOffset.$2;
    if (!canPlacePiece(testX, testY, rotatedPiece)) return;
    currentPiece = rotatedPiece;
    currentX = testX;
    currentY = testY;
    currentRotation = nextRotation;
    _lastMoveWasRotation = true;
    _updateLockDelayAfterAction(resetWhenGrounded: true);
    audioService?.playRotate();
    notifyListeners();
  }

  Tetromino _spawnOrientation(Tetromino piece) =>
      gameplaySettings.rotationMode == RotationMode.classic
          ? ClassicRotation.pieceAt(piece, 0)
          : piece;

  bool _isOPiece(Tetromino piece) =>
      piece.color.toARGB32() == Colors.yellow.toARGB32();

  bool _isIPiece(Tetromino piece) =>
      piece.color.toARGB32() == Colors.cyan.toARGB32();

  (int, int) _srsTrimOffset(Tetromino piece, int rotation) {
    if (_isIPiece(piece)) {
      return (0, 0);
    }
    return const [(0, 0), (1, 0), (0, 1), (0, 0)][rotation];
  }

  List<(int, int)> _wallKicks(Tetromino piece, int from, int to) {
    const jlstz = <String, List<(int, int)>>{
      '0>1': [(0, 0), (-1, 0), (-1, 1), (0, -2), (-1, -2)],
      '1>0': [(0, 0), (1, 0), (1, -1), (0, 2), (1, 2)],
      '1>2': [(0, 0), (1, 0), (1, -1), (0, 2), (1, 2)],
      '2>1': [(0, 0), (-1, 0), (-1, 1), (0, -2), (-1, -2)],
      '2>3': [(0, 0), (1, 0), (1, 1), (0, -2), (1, -2)],
      '3>2': [(0, 0), (-1, 0), (-1, -1), (0, 2), (-1, 2)],
      '3>0': [(0, 0), (-1, 0), (-1, -1), (0, 2), (-1, 2)],
      '0>3': [(0, 0), (1, 0), (1, 1), (0, -2), (1, -2)],
    };
    const i = <String, List<(int, int)>>{
      '0>1': [(0, 0), (-2, 0), (1, 0), (-2, -1), (1, 2)],
      '1>0': [(0, 0), (2, 0), (-1, 0), (2, 1), (-1, -2)],
      '1>2': [(0, 0), (-1, 0), (2, 0), (-1, 2), (2, -1)],
      '2>1': [(0, 0), (1, 0), (-2, 0), (1, -2), (-2, 1)],
      '2>3': [(0, 0), (2, 0), (-1, 0), (2, 1), (-1, -2)],
      '3>2': [(0, 0), (-2, 0), (1, 0), (-2, -1), (1, 2)],
      '3>0': [(0, 0), (1, 0), (-2, 0), (1, -2), (-2, 1)],
      '0>3': [(0, 0), (-1, 0), (2, 0), (-1, 2), (2, -1)],
    };
    return (_isIPiece(piece) ? i : jlstz)['$from>$to'] ?? const [(0, 0)];
  }

  void dropPiece() {
    if (currentPiece == null || isAnimatingClear) return;

    // Prevent hard drop during grace period
    if (isNewPieceGracePeriod) return;

    // Set slamming flag to lock horizontal position
    isSlamming = true;

    // Store the starting position for trail animation
    int startY = currentY;

    // Calculate the final position
    while (canPlacePiece(currentX, currentY + 1, currentPiece!)) {
      currentY++;
    }
    if (currentY != startY) _lastMoveWasRotation = false;

    audioService?.playDrop();

    // Create trail animation if the piece moved more than 1 row
    if (currentY > startY + 1) {
      _createTrailAnimation(startY, currentY);
    }

    placePiece();
    notifyListeners();
  }

  void _updateLockDelayAfterAction({required bool resetWhenGrounded}) {
    final piece = currentPiece;
    if (piece == null) return;

    if (canPlacePiece(currentX, currentY + 1, piece)) {
      _cancelLockDelay();
      return;
    }

    if (_lockDelayTimer == null) {
      _startLockDelay();
      return;
    }

    if (resetWhenGrounded &&
        _lockDelayResetCount < GameConstants.maxLockDelayResets) {
      _lockDelayResetCount++;
      _startLockDelay(restart: true);
    }
  }

  void _startLockDelay({bool restart = false}) {
    if (currentPiece == null || isPaused || isGameOver) return;
    if (_lockDelayTimer != null && !restart) return;

    _lockDelayTimer?.cancel();
    _remainingLockDelay = lockDelay;
    _lockDelayDeadline = DateTime.now().add(lockDelay);
    _lockDelayTimer = Timer(lockDelay, _lockCurrentPiece);
    notifyListeners();
  }

  void _lockCurrentPiece() {
    _lockDelayTimer = null;
    _lockDelayDeadline = null;
    _remainingLockDelay = Duration.zero;
    if (!isGameRunning || isPaused || currentPiece == null) return;

    if (canPlacePiece(currentX, currentY + 1, currentPiece!)) return;
    placePiece();
    notifyListeners();
  }

  void _pauseLockDelay() {
    final deadline = _lockDelayDeadline;
    if (_lockDelayTimer == null || deadline == null) return;

    _remainingLockDelay = deadline.difference(DateTime.now());
    if (_remainingLockDelay.isNegative) {
      _remainingLockDelay = Duration.zero;
    }
    _lockDelayPaused = true;
    _lockDelayTimer?.cancel();
    _lockDelayTimer = null;
    _lockDelayDeadline = null;
  }

  void _resumeLockDelay() {
    if (!_lockDelayPaused) return;
    _lockDelayPaused = false;
    if (currentPiece == null) {
      _remainingLockDelay = Duration.zero;
      return;
    }

    final remaining = _remainingLockDelay;
    _lockDelayDeadline = DateTime.now().add(remaining);
    _lockDelayTimer = Timer(remaining, _lockCurrentPiece);
  }

  void _cancelLockDelay() {
    _lockDelayPaused = false;
    _lockDelayTimer?.cancel();
    _lockDelayTimer = null;
    _lockDelayDeadline = null;
    _remainingLockDelay = Duration.zero;
  }

  void _createTrailAnimation(int startY, int endY) {
    if (currentPiece == null) return;

    // Clear any existing trail
    trailBlocks.clear();

    // Create trail blocks for each position the piece passed through
    // Only create trail for the last few positions to make it more visible
    int trailLength = (endY - startY).clamp(3, 8); // Limit trail length
    int trailStart = (endY - trailLength).clamp(startY, endY);

    for (int y = trailStart; y < endY; y++) {
      for (int row = 0; row < currentPiece!.shape.length; row++) {
        for (int col = 0; col < currentPiece!.shape[row].length; col++) {
          if (currentPiece!.shape[row][col] == 1) {
            int newX = currentX + col;
            int newY = y + row;

            if (newY >= GameConstants.previewRows &&
                newY < GameConstants.boardHeight + GameConstants.previewRows &&
                newX >= 0 &&
                newX < GameConstants.boardWidth) {
              double intensity = (y - trailStart) / trailLength; // 0.0 to 1.0
              trailBlocks.add({
                'x': newX,
                'y': newY,
                'color': currentPiece!.color,
                'intensity': intensity, // How bright this trail block should be
              });
            }
          }
        }
      }
    }

    // Start trail animation
    if (trailBlocks.isNotEmpty) {
      isAnimatingTrail = true;
      _startTrailAnimation();
    }
  }

  void _startTrailAnimation() {
    // Trail animation duration - quick and snappy
    trailAnimationTimer = Timer(const Duration(milliseconds: 200), () {
      // Animation complete - clear the trail
      trailBlocks.clear();
      isAnimatingTrail = false;
      trailAnimationTimer?.cancel();
      trailAnimationTimer = null;
      notifyListeners();
    });

    // Trigger immediate update to start the animation
    notifyListeners();
  }

  void _startNewPieceGracePeriod() {
    // Cancel any existing grace period timer
    gracePeriodTimer?.cancel();

    // Set grace period flag
    isNewPieceGracePeriod = true;

    // Start grace period timer - short delay to prevent accidental input
    gracePeriodTimer = Timer(const Duration(milliseconds: 200), () {
      isNewPieceGracePeriod = false;
      gracePeriodTimer = null;
    });
  }

  void holdPiece() {
    if (isAnimatingClear || !enableHold || !canHold || currentPiece == null) {
      return;
    }

    _cancelLockDelay();
    _lockDelayResetCount = 0;
    audioService?.playHold();

    if (heldPiece == null) {
      // First time holding - store current piece and spawn next
      heldPiece = currentPiece;
      spawnNewPiece();
    } else {
      // Swap current piece with held piece
      Tetromino temp = currentPiece!;
      currentPiece = _spawnOrientation(heldPiece!);
      heldPiece = temp;

      // Reset position for the swapped piece
      currentX = gameplaySettings.rotationMode == RotationMode.classic
          ? GameConstants.boardWidth ~/ 2 +
              ClassicRotation.trimOffset(currentPiece!, 0).$1
          : GameConstants.boardWidth ~/ 2 - 1;
      currentY = GameConstants.previewRows;
      currentRotation = 0;

      // Check if the swapped piece can be placed
      if (!canPlacePiece(currentX, currentY, currentPiece!)) {
        // If it can't be placed, game over
        isGameOver = true;
        isGameRunning = false;
        gameTimer?.cancel();
      }
    }

    canHold = false; // Prevent holding again until next piece
    notifyListeners();
  }

  int calculateGhostPieceY() {
    if (currentPiece == null) return currentY;

    int ghostY = currentY;
    while (canPlacePiece(currentX, ghostY + 1, currentPiece!)) {
      ghostY++;
    }
    return ghostY;
  }

  List<List<Color?>> getBoardWithCurrentPiece({bool showGhost = true}) {
    List<List<Color?>> displayBoard = List.generate(
      GameConstants.boardHeight + GameConstants.previewRows,
      (row) =>
          List.generate(GameConstants.boardWidth, (col) => board[row][col]),
    );

    if (currentPiece != null) {
      // First, draw the ghost piece (shadow)
      int ghostY = calculateGhostPieceY();
      if (showGhost && ghostY != currentY) {
        // Only show ghost if it's different from current position
        for (int row = 0; row < currentPiece!.shape.length; row++) {
          for (int col = 0; col < currentPiece!.shape[row].length; col++) {
            if (currentPiece!.shape[row][col] == 1) {
              int newX = currentX + col;
              int newY = ghostY + row;

              if (newY >= 0 &&
                  newY <
                      GameConstants.boardHeight + GameConstants.previewRows &&
                  newX >= 0 &&
                  newX < GameConstants.boardWidth &&
                  displayBoard[newY][newX] == null) {
                // Use light blue color for ghost piece
                displayBoard[newY][newX] = GameConstants.ghostPieceColor;
              }
            }
          }
        }
      }

      // Then, draw the current piece (on top of ghost)
      for (int row = 0; row < currentPiece!.shape.length; row++) {
        for (int col = 0; col < currentPiece!.shape[row].length; col++) {
          if (currentPiece!.shape[row][col] == 1) {
            int newX = currentX + col;
            int newY = currentY + row;

            if (newY >= 0 &&
                newY < GameConstants.boardHeight + GameConstants.previewRows &&
                newX >= 0 &&
                newX < GameConstants.boardWidth) {
              displayBoard[newY][newX] = currentPiece!.color;
            }
          }
        }
      }
    }

    return displayBoard;
  }

  bool isLineClearingAnimation(int row) {
    return clearingLines.contains(row);
  }

  Map<String, dynamic>? getTrailBlock(int x, int y) {
    if (!isAnimatingTrail) return null;

    for (var block in trailBlocks) {
      if (block['x'] == x && block['y'] == y) {
        return block;
      }
    }
    return null;
  }

  // ── Multiplayer helpers ───────────────────────────────────────────────────

  /// Push [lines] garbage rows onto the bottom of the board.
  /// Each garbage row is solid except for one random gap column.
  /// This is only called when in a multiplayer game.
  void receiveGarbage(int lines) {
    if (isGameOver || lines <= 0) return;
    final safeLines = min(lines, board.length);
    if (isAnimatingClear) {
      _pendingGarbageLines = min(
        board.length,
        _pendingGarbageLines + safeLines,
      );
      return;
    }

    final gapColumn = Random().nextInt(GameConstants.boardWidth);
    const garbageColor = Color(0xFF607080); // grey-blue, distinct from pieces

    for (int i = 0; i < safeLines; i++) {
      // Remove the topmost row (shifts the visible stack up by one)
      board.removeAt(0);
      // Append a new garbage row at the bottom
      final row = List<Color?>.filled(GameConstants.boardWidth, garbageColor);
      row[gapColumn] = null; // the clearable gap
      board.add(row);
    }

    // If the current piece now overlaps the pushed-up stack, move it up
    if (currentPiece != null &&
        !canPlacePiece(currentX, currentY, currentPiece!)) {
      while (
          currentY > 0 && !canPlacePiece(currentX, currentY, currentPiece!)) {
        currentY--;
      }
      if (!canPlacePiece(currentX, currentY, currentPiece!)) {
        isGameOver = true;
        isGameRunning = false;
        gameTimer?.cancel();
        audioService?.playGameOver();
        notifyListeners();
        return;
      }
    }

    notifyListeners();
  }

  /// Returns the 200 visible cells (20 rows × 10 cols) as palette indices.
  /// 0 = empty, 1–7 = piece colours, 8 = garbage.
  /// Used to send a compact board snapshot to the opponent.
  List<int> exportBoardSnapshot() {
    final displayBoard = getBoardWithCurrentPiece();
    final cells = <int>[];
    for (int row = GameConstants.previewRows;
        row < GameConstants.boardHeight + GameConstants.previewRows;
        row++) {
      for (int col = 0; col < GameConstants.boardWidth; col++) {
        cells.add(_colorToIndex(displayBoard[row][col]));
      }
    }
    return cells;
  }

  static int _colorToIndex(Color? c) {
    if (c == null || c == GameConstants.ghostPieceColor) return 0;
    // Map all known piece colours (original + theme-adapted variants) to
    // a stable palette index used by OpponentBoard.
    switch (c.toARGB32()) {
      case 0xFF00BCD4: // I cyan
      case 0xFF007787:
        return 1;
      case 0xFFFFEB3B: // O yellow
      case 0xFF776D1B:
        return 2;
      case 0xFF9C27B0: // T purple
      case 0xFFBA68C8:
        return 3;
      case 0xFF4CAF50: // S green
      case 0xFF357A38:
        return 4;
      case 0xFFF44336: // Z red
        return 5;
      case 0xFF2196F3: // J blue
      case 0xFF196FB5:
        return 6;
      case 0xFFFF9800: // L orange
      case 0xFF9D5D00:
        return 7;
      case 0xFF607080: // garbage
        return 8;
      default:
        return 1; // unknown filled cell → show as filled
    }
  }

  @override
  void dispose() {
    gameTimer?.cancel();
    clearAnimationTimer?.cancel();
    trailAnimationTimer?.cancel();
    gracePeriodTimer?.cancel();
    _lockDelayTimer?.cancel();
    super.dispose();
  }
}
