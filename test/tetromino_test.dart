import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:block_drop/models/tetromino.dart';

void main() {
  group('Tetromino Tests', () {
    test('rotates each piece shape right and left correctly', () {
      // (name, shape, color, expected right, expected left)
      final cases =
          <(String, List<List<int>>, Color, List<List<int>>, List<List<int>>)>[
        (
          'I',
          [
            [0, 0, 0, 0],
            [1, 1, 1, 1],
            [0, 0, 0, 0],
            [0, 0, 0, 0]
          ],
          Colors.cyan,
          [
            [0, 0, 1, 0],
            [0, 0, 1, 0],
            [0, 0, 1, 0],
            [0, 0, 1, 0]
          ],
          [
            [0, 1, 0, 0],
            [0, 1, 0, 0],
            [0, 1, 0, 0],
            [0, 1, 0, 0]
          ],
        ),
        (
          'O',
          [
            [1, 1],
            [1, 1]
          ],
          Colors.yellow,
          [
            [1, 1],
            [1, 1]
          ],
          [
            [1, 1],
            [1, 1]
          ],
        ),
        (
          'T',
          [
            [0, 1, 0],
            [1, 1, 1]
          ],
          Colors.purple,
          [
            [1, 0],
            [1, 1],
            [1, 0]
          ],
          [
            [0, 1],
            [1, 1],
            [0, 1]
          ],
        ),
        (
          'L',
          [
            [0, 0, 1],
            [1, 1, 1]
          ],
          Colors.orange,
          [
            [1, 0],
            [1, 0],
            [1, 1]
          ],
          [
            [1, 1],
            [0, 1],
            [0, 1]
          ],
        ),
        (
          'J',
          [
            [1, 0, 0],
            [1, 1, 1]
          ],
          Colors.blue,
          [
            [1, 1],
            [1, 0],
            [1, 0]
          ],
          [
            [0, 1],
            [0, 1],
            [1, 1]
          ],
        ),
        (
          'S',
          [
            [0, 1, 1],
            [1, 1, 0]
          ],
          Colors.green,
          [
            [1, 0],
            [1, 1],
            [0, 1]
          ],
          [
            [1, 0],
            [1, 1],
            [0, 1]
          ],
        ),
        (
          'Z',
          [
            [1, 1, 0],
            [0, 1, 1]
          ],
          Colors.red,
          [
            [0, 1],
            [1, 1],
            [1, 0]
          ],
          [
            [0, 1],
            [1, 1],
            [1, 0]
          ],
        ),
      ];

      for (final (name, shape, color, right, left) in cases) {
        final piece = Tetromino(shape: shape, color: color);

        for (final (rotated, expected) in [
          (piece.rotateRight(), right),
          (piece.rotateLeft(), left),
        ]) {
          expect(rotated.shape.length, shape[0].length, reason: name);
          expect(rotated.shape[0].length, shape.length, reason: name);
          expect(rotated.shape, equals(expected), reason: name);
          expect(rotated.color, color, reason: name);
        }
      }
    });

    test('should have valid shapes for all pieces', () {
      for (final piece in Tetromino.pieces) {
        expect(piece.shape, isNotEmpty);
        expect(piece.shape[0], isNotEmpty);

        // All rows should have the same length
        final expectedLength = piece.shape[0].length;
        for (final row in piece.shape) {
          expect(row.length, expectedLength);
        }

        // Should contain at least one block
        bool hasBlock = false;
        for (final row in piece.shape) {
          for (final cell in row) {
            if (cell == 1) {
              hasBlock = true;
              break;
            }
          }
          if (hasBlock) break;
        }
        expect(hasBlock, true);
      }
    });

    test('should have unique colors for all pieces', () {
      final colors = Tetromino.pieces.map((piece) => piece.color).toSet();
      expect(colors.length, Tetromino.pieces.length);
    });

    test('rotations round-trip back to the original for every piece', () {
      for (final piece in Tetromino.pieces) {
        var right = piece;
        var left = piece;
        for (int i = 0; i < 4; i++) {
          right = right.rotateRight();
          left = left.rotateLeft();
        }

        // Four turns either way return to the original orientation.
        expect(right.shape, equals(piece.shape));
        expect(right.color, piece.color);
        expect(left.shape, equals(piece.shape));
        expect(left.color, piece.color);

        // Left and right rotations undo each other.
        expect(piece.rotateLeft().rotateRight().shape, equals(piece.shape));
        expect(piece.rotateRight().rotateLeft().shape, equals(piece.shape));
      }
    });

    test('7-bag yields all 7 distinct pieces in each bag', () {
      final bag = TetrominoBag();

      for (int round = 1; round <= 2; round++) {
        final colors = List.generate(7, (_) => bag.next().color);

        // Every piece in each bag must be unique, including refilled bags.
        expect(
          colors.toSet().length,
          7,
          reason: 'Bag $round must contain exactly one of each piece type',
        );
      }
    });

    test('seeded 7-bags yield the same piece sequence', () {
      final firstBag = TetrominoBag(seed: 20260627);
      final secondBag = TetrominoBag(seed: 20260627);

      final firstSequence = List.generate(21, (_) => firstBag.next().color);
      final secondSequence = List.generate(21, (_) => secondBag.next().color);

      expect(firstSequence, equals(secondSequence));
    });

    test('reset restarts a seeded 7-bag from the same sequence', () {
      final bag = TetrominoBag(seed: 42);

      final firstRun = List.generate(14, (_) => bag.next().color);
      bag.reset();
      final secondRun = List.generate(14, (_) => bag.next().color);

      expect(secondRun, equals(firstRun));
    });
  });
}
