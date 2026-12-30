import 'dart:convert';

import 'package:badgemagic/models/clipart.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  // A 2x2 square somewhere in an otherwise empty 44x11 drawing.
  List<List<int>> drawing() => List.generate(
      11,
      (row) => List.generate(
          44, (col) => row >= 4 && row < 6 && col >= 20 && col < 22 ? 1 : 0));

  for (var padding = 0; padding <= Clipart.maxPadding; padding++) {
    test('A small drawing is as wide as its pixels plus $padding on each side',
        () {
      final clipart = Clipart(pixels: drawing(), padding: padding);

      expect(clipart.width, 2 + 2 * padding);
      expect(clipart.matrix, hasLength(11));
      for (final row in clipart.matrix) {
        expect(row, hasLength(clipart.width));
        expect(row.take(padding), everyElement(0));
        expect(row.skip(padding + 2), everyElement(0));
      }
      expect(clipart.matrix.expand((row) => row).where((p) => p == 1),
          hasLength(4));
    });

    test('Padding $padding survives saving', () {
      final clipart = Clipart(pixels: drawing(), padding: padding);
      final loaded = Clipart.fromJson(jsonDecode(jsonEncode(clipart)));

      expect(loaded.padding, padding);
      expect(loaded.matrix, clipart.matrix);
    });
  }

  test('The default padding keeps the file format of older versions', () {
    expect(Clipart(pixels: drawing()).toJson(), isA<List<Object?>>());
    final old = Clipart.fromJson(drawing());
    expect(old.padding, Clipart.defaultPadding);
    expect(old.width, 4);
  });

  test('An empty drawing has no width', () {
    final empty = Clipart(pixels: List.generate(11, (_) => List.filled(44, 0)));
    expect(empty.isEmpty, isTrue);
    expect(empty.width, 0);
  });

  for (final broken in <Object?>[
    null,
    <Object?>[],
    [<int>[]],
    [
      [1, 0],
      [1]
    ],
    [
      [2]
    ],
    ['x'],
    {
      'pixels': [
        [1]
      ],
      'padding': 4
    },
    {
      'pixels': [
        [1]
      ],
      'padding': -1
    },
    {'padding': 1},
  ]) {
    test('Rejects $broken', () {
      expect(() => Clipart.fromJson(broken), throwsA(anything));
    });
  }
}
