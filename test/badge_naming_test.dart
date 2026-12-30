import 'package:badgemagic/others/badge_naming.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  for (final (message, name) in [
    ('Hello', 'Hello'),
    ('  Hello   there ', 'Hello there'),
    ('Hi <<52>> you', 'Hi you'),
    ('One|Two', 'One Two'),
    ('a/b\\c:d*e?f"g<h>i', 'a b c d e f g h i'),
    ('Wait...', 'Wait'),
    ('../..', 'Badge'),
    ('<<3>>', 'Badge'),
    ('', 'Badge'),
    ('x' * 60, 'x' * 40),
  ]) {
    test('"$message" is saved as "$name"', () {
      expect(suggestBadgeName(message, fallback: 'Badge'), name);
    });
  }
}
