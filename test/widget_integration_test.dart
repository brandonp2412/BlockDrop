import 'package:block_drop/main.dart';
import 'package:block_drop/screens/block_drop_game_screen.dart';
import 'package:block_drop/settings/settings_provider.dart';
import 'package:block_drop/widgets/game_board.dart';
import 'package:block_drop/widgets/hold_piece_display.dart';
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  group('Widget Integration Tests', () {
    testWidgets('all HUD labels are visible on startup', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(const BlockDropApp());
      await tester.pump();

      expect(find.textContaining('Score'), findsOneWidget);
      expect(find.textContaining('Level'), findsOneWidget);
      expect(find.textContaining('Lines'), findsOneWidget);
      expect(find.text('Hold:'), findsOneWidget);
      expect(find.text('Next:'), findsOneWidget);
    });

    testWidgets('settings screen opens with expected options', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(const BlockDropApp());
      await tester.pump();

      await tester.tap(find.byIcon(Icons.settings));
      await tester.pumpAndSettle();

      // AppBar title
      expect(find.text('Settings'), findsOneWidget);

      // Game control buttons
      expect(find.text('Resume'), findsOneWidget);
      expect(find.text('Restart'), findsOneWidget);
      expect(find.text('Quit'), findsOneWidget);

      // Sound settings
      expect(find.text('Music'), findsOneWidget);
      expect(find.text('Sound Effects'), findsOneWidget);
    });

    testWidgets('Space drops pieces without activating the fullscreen cog', (
      WidgetTester tester,
    ) async {
      tester.view.physicalSize = const Size(960, 1080);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      SharedPreferences.setMockInitialValues({'fullscreen_board': true});
      addTearDown(() => SharedPreferences.setMockInitialValues({}));

      await tester.pumpWidget(const BlockDropApp());
      await tester.pump(const Duration(milliseconds: 250));
      final gameLogic =
          tester.widget<GameBoard>(find.byType(GameBoard)).gameLogic;
      gameLogic.gameTimer?.cancel();

      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.space);
      await tester.pumpAndSettle();

      expect(gameLogic.board.expand((row) => row).any((cell) => cell != null),
          isTrue);
      expect(find.text('Settings'), findsNothing);
      expect(gameLogic.isPaused, isFalse);

      await tester.tap(find.byIcon(Icons.settings_outlined));
      await tester.pumpAndSettle();
      expect(find.text('Settings'), findsOneWidget);
    }, variant: TargetPlatformVariant({TargetPlatform.linux}));

    testWidgets('main game uses the classic layout by default', (
      WidgetTester tester,
    ) async {
      SharedPreferences.setMockInitialValues({});
      final settings = SettingsProvider();
      await settings.load();
      tester.view.physicalSize = const Size(400, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(() => SharedPreferences.setMockInitialValues({}));

      await tester.pumpWidget(
        MaterialApp(home: BlockDropGameScreen(settings: settings)),
      );
      await tester.pump();

      expect(settings.fullscreenBoard, isFalse);
      expect(find.text('Score: 0'), findsOneWidget);
      expect(find.text('Hold:'), findsOneWidget);
      expect(find.text('Next:'), findsOneWidget);
      expect(
        find.byKey(const ValueKey('fullscreen-game-board')),
        findsNothing,
      );
    });

    testWidgets('fullscreen game layout can be enabled', (
      WidgetTester tester,
    ) async {
      SharedPreferences.setMockInitialValues({});
      final settings = SettingsProvider();
      await settings.setFullscreenBoard(true);
      tester.view.physicalSize = const Size(400, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(() => SharedPreferences.setMockInitialValues({}));

      await tester.pumpWidget(
        MaterialApp(home: BlockDropGameScreen(settings: settings)),
      );
      await tester.pump();

      expect(
        find.byKey(const ValueKey('fullscreen-game-board')),
        findsOneWidget,
      );
      final boardRect = tester.getRect(
        find.byKey(const ValueKey('fullscreen-game-board')),
      );
      final hudRect = tester.getRect(
        find.byKey(const ValueKey('fullscreen-game-hud')),
      );
      expect(hudRect.width, lessThan(boardRect.width * 0.25));
      expect(hudRect.height, greaterThan(hudRect.width));
      expect(hudRect.left,
          greaterThan(boardRect.center.dx + boardRect.width * 0.2));
      expect(find.text('HOLD'), findsOneWidget);
      expect(find.text('NEXT'), findsOneWidget);
      expect(
        tester
            .getSize(find.byKey(const ValueKey('fullscreen-game-board')))
            .height,
        greaterThan(790),
      );
    });

    testWidgets('fullscreen touch controls stay below the board', (
      WidgetTester tester,
    ) async {
      tester.view.physicalSize = const Size(400, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      SharedPreferences.setMockInitialValues({
        'fullscreen_board': true,
        'show_on_screen_controls': true,
      });
      addTearDown(() => SharedPreferences.setMockInitialValues({}));

      await tester.pumpWidget(const BlockDropApp());
      await tester.pumpAndSettle();

      final board = tester.getRect(
        find.byKey(const ValueKey('fullscreen-game-board')),
      );
      final controls = tester.getRect(
        find.byKey(const Key('hard-drop-control')),
      );
      expect(controls.top, greaterThan(board.bottom));
    });

    testWidgets('solo game yields input and gravity while covered', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(const BlockDropApp());
      await tester.pumpAndSettle();
      final board = find.byType(GameBoard);
      final game = tester.widget<GameBoard>(board).gameLogic;
      final navigator = Navigator.of(tester.element(board));
      final route = MaterialPageRoute<void>(
        builder: (_) => const Scaffold(body: Text('Multiplayer')),
      );
      navigator.push(route);
      await tester.pumpAndSettle();

      expect(game.isPaused, isTrue);
      expect(game.gameTimer, isNull);
      await tester.sendKeyEvent(LogicalKeyboardKey.space);
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(game.board.expand((row) => row).every((cell) => cell == null),
          isTrue);
      expect(find.text('Multiplayer'), findsOneWidget);

      navigator.pop();
      await tester.pumpAndSettle();
      expect(game.isPaused, isFalse);
      expect(find.byType(GameBoard), findsOneWidget);
    });

    testWidgets('on-screen soft drop respects the disabled gameplay rule', (
      WidgetTester tester,
    ) async {
      SharedPreferences.setMockInitialValues({});
      final settings = SettingsProvider();
      await settings.setShowOnScreenControls(true);
      await settings.setGameplaySettings(
        settings.gameplay.copyWith(softDropEnabled: false),
      );
      addTearDown(() => SharedPreferences.setMockInitialValues({}));

      await tester.pumpWidget(
        MaterialApp(home: BlockDropGameScreen(settings: settings)),
      );
      await tester.pump(const Duration(milliseconds: 250));

      final gameLogic =
          tester.widget<GameBoard>(find.byType(GameBoard)).gameLogic;
      gameLogic.gameTimer?.cancel();
      gameLogic.isNewPieceGracePeriod = false;
      final startingY = gameLogic.currentY;

      await tester.tap(find.byKey(const Key('soft-drop-control')));
      await tester.pump();

      expect(gameLogic.currentY, startingY);
    });

    testWidgets('Resume button in settings returns to the game', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(const BlockDropApp());
      await tester.pump();

      await tester.tap(find.byIcon(Icons.settings));
      await tester.pumpAndSettle();
      expect(find.text('Settings'), findsOneWidget);

      await tester.tap(find.text('Resume'));
      await tester.pumpAndSettle();

      // Back on the game screen — HUD labels must be visible again
      expect(find.textContaining('Score'), findsOneWidget);
      expect(find.text('Hold:'), findsOneWidget);
      expect(find.text('Next:'), findsOneWidget);
    });

    testWidgets('tapping the Hold label holds the current piece', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(const BlockDropApp());
      await tester.pump();

      // "HOLD" is inside a GestureDetector — tapping it triggers holdPiece()
      await tester.tap(find.text('Hold:'));
      await tester.pump();

      // Game is still running and HUD is intact
      expect(find.textContaining('Score'), findsOneWidget);
      expect(find.text('Hold:'), findsOneWidget);
      expect(find.text('Next:'), findsOneWidget);
    });

    testWidgets('optional upward swipe holds the active piece', (
      WidgetTester tester,
    ) async {
      SharedPreferences.setMockInitialValues({});
      final settings = SettingsProvider();
      await settings.setGameplaySettings(
        settings.gameplay.copyWith(swipeUpHoldEnabled: true),
      );
      addTearDown(() => SharedPreferences.setMockInitialValues({}));

      await tester.pumpWidget(
        MaterialApp(home: BlockDropGameScreen(settings: settings)),
      );
      await tester.pump();

      final gameLogic =
          tester.widget<GameBoard>(find.byType(GameBoard)).gameLogic;
      expect(gameLogic.heldPiece, isNull);

      final gesture = await tester.startGesture(
        tester.getCenter(find.byType(GameBoard)),
      );
      for (int i = 0; i < 3; i++) {
        await gesture.moveBy(const Offset(0, -25));
        await tester.pump(const Duration(milliseconds: 16));
      }
      await gesture.up();
      await tester.pump();

      expect(gameLogic.heldPiece, isNotNull);
      expect(gameLogic.canHold, isFalse);
    });

    testWidgets('Android TV D-pad up holds when swipe-up hold is enabled', (
      WidgetTester tester,
    ) async {
      SharedPreferences.setMockInitialValues({});
      addTearDown(() => SharedPreferences.setMockInitialValues({}));
      final settings = SettingsProvider();
      await settings.setGameplaySettings(
        settings.gameplay.copyWith(swipeUpHoldEnabled: true),
      );

      debugDefaultTargetPlatformOverride = TargetPlatform.android;
      try {
        await tester.pumpWidget(
          MaterialApp(home: BlockDropGameScreen(settings: settings)),
        );
        await tester.pump();
        final gameLogic =
            tester.widget<GameBoard>(find.byType(GameBoard)).gameLogic;

        await tester.sendKeyEvent(LogicalKeyboardKey.arrowUp);
        await tester.pump();

        expect(gameLogic.heldPiece, isNotNull);
        expect(gameLogic.canHold, isFalse);
      } finally {
        debugDefaultTargetPlatformOverride = null;
      }
    });

    testWidgets('saved solo game is restored by a fresh game screen', (
      WidgetTester tester,
    ) async {
      SharedPreferences.setMockInitialValues({});
      addTearDown(() => SharedPreferences.setMockInitialValues({}));
      final settings = SettingsProvider();

      await tester.pumpWidget(
        MaterialApp(home: BlockDropGameScreen(settings: settings)),
      );
      await tester.pump();
      final firstGame =
          tester.widget<GameBoard>(find.byType(GameBoard)).gameLogic;
      firstGame.gameTimer?.cancel();
      firstGame.score = 777;
      firstGame.linesCleared = 6;
      await settings.saveGameSnapshot(firstGame.createSnapshot());

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump();

      final reloadedSettings = SettingsProvider();
      await reloadedSettings.load();
      await tester.pumpWidget(
        MaterialApp(home: BlockDropGameScreen(settings: reloadedSettings)),
      );
      await tester.pump();
      final restoredGame =
          tester.widget<GameBoard>(find.byType(GameBoard)).gameLogic;

      expect(restoredGame.score, 777);
      expect(restoredGame.linesCleared, 6);
      expect(restoredGame.isGameRunning, isTrue);
    });

    testWidgets('short horizontal flick still moves one column', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(const BlockDropApp());
      await tester.pump(const Duration(milliseconds: 250));

      final gameLogic =
          tester.widget<GameBoard>(find.byType(GameBoard)).gameLogic;
      gameLogic.gameTimer?.cancel();
      gameLogic.isNewPieceGracePeriod = false;
      final startingX = gameLogic.currentX;

      await tester.fling(
        find.byType(GameBoard),
        const Offset(20, 0),
        1000,
      );
      await tester.pump();

      expect(gameLogic.currentX, startingX + 1);
    });

    testWidgets('hold preview availability resets after the piece locks', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(const BlockDropApp());
      await tester.pump();

      await tester.tap(find.text('Hold:'));
      await tester.pump();

      HoldPieceDisplay holdPreview = tester.widget(
        find.byType(HoldPieceDisplay),
      );
      expect(holdPreview.isAvailable, isFalse);

      await tester.pump(const Duration(milliseconds: 201));
      final gameLogic =
          tester.widget<GameBoard>(find.byType(GameBoard)).gameLogic;
      gameLogic.dropPiece();
      await tester.pump();

      holdPreview = tester.widget(find.byType(HoldPieceDisplay));
      expect(holdPreview.isAvailable, isTrue);
    });

    testWidgets(
      'downward drag with horizontal drift does not move piece sideways',
      (WidgetTester tester) async {
        await tester.pumpWidget(const BlockDropApp());
        // Wait for grace period to expire
        await tester.pump(const Duration(milliseconds: 500));

        final gameLogic =
            tester.widget<GameBoard>(find.byType(GameBoard)).gameLogic;
        final int startX = gameLogic.currentX;

        // Simulate dragging mostly downward but with horizontal drift —
        // the exact motion that previously caused the piece to slide sideways.
        // Total: dy=120, dx=25 (primarily down).
        final center = tester.getCenter(find.byType(GameBoard));
        final gesture = await tester.startGesture(center);
        for (int i = 0; i < 10; i++) {
          await gesture.moveBy(const Offset(-2.5, 12));
          await tester.pump(const Duration(milliseconds: 16));
        }
        await gesture.up();
        await tester.pump();

        expect(
          gameLogic.currentX,
          startX,
          reason:
              'Piece should not move horizontally when gesture is primarily downward',
        );
      },
    );

    testWidgets(
      'horizontal drag with slight vertical drift moves piece sideways',
      (WidgetTester tester) async {
        await tester.pumpWidget(const BlockDropApp());
        await tester.pump(const Duration(milliseconds: 500));

        final gameLogic =
            tester.widget<GameBoard>(find.byType(GameBoard)).gameLogic;
        final int startX = gameLogic.currentX;

        // Simulate dragging mostly rightward — should move piece right.
        // Total: dx=120, dy=6 (primarily horizontal).
        final center = tester.getCenter(find.byType(GameBoard));
        final gesture = await tester.startGesture(center);
        for (int i = 0; i < 6; i++) {
          await gesture.moveBy(const Offset(20, 1));
          await tester.pump(const Duration(milliseconds: 16));
        }
        await gesture.up();
        await tester.pump();

        expect(
          gameLogic.currentX,
          greaterThan(startX),
          reason: 'Piece should move right on a rightward horizontal drag',
        );
      },
    );

    testWidgets('horizontal drag distance maps directly to board columns', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(const BlockDropApp());
      await tester.pump(const Duration(milliseconds: 500));

      final gameLogic =
          tester.widget<GameBoard>(find.byType(GameBoard)).gameLogic;
      final int startX = gameLogic.currentX;
      final center = tester.getCenter(find.byType(GameBoard));
      final gesture = await tester.startGesture(center);

      await gesture.moveBy(const Offset(-54, 0));
      await tester.pump();
      await gesture.moveBy(const Offset(-1, 0));
      await tester.pump();
      expect(gameLogic.currentX, startX - 3);

      await gesture.moveBy(const Offset(19, 0));
      await tester.pump();
      expect(gameLogic.currentX, startX - 2);

      await gesture.up();
    });
  });
}
