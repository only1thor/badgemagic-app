import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

/// Remembers which number each saved clipart has.
///
/// Messages refer to a clipart by its number, as in `<<52>>`, so the number
/// must stay the same between app starts.
class ClipartIdStorage {
  static const String _key = 'clipart_ids';

  /// Returns the number of [filename], assigning the lowest free one that is
  /// at least [firstId] if it has none yet.
  static Future<int> idFor(String filename, {required int firstId}) async {
    final ids = await _read();
    final known = ids[filename];
    if (known != null && known >= firstId) return known;

    final taken = {
      for (final entry in ids.entries)
        if (entry.key != filename) entry.value
    };
    var id = firstId;
    while (taken.contains(id)) {
      id++;
    }
    ids[filename] = id;
    await _write(ids);
    return id;
  }

  /// Frees the numbers of all cliparts that are not in [filenames].
  static Future<void> keepOnly(Iterable<String> filenames) async {
    final existing = filenames.toSet();
    final ids = await _read();
    final before = ids.length;
    ids.removeWhere((filename, _) => !existing.contains(filename));
    if (ids.length != before) await _write(ids);
  }

  static Future<Map<String, int>> _read() async {
    final prefs = await SharedPreferences.getInstance();
    final stored = prefs.getString(_key);
    return stored == null ? {} : Map<String, int>.from(jsonDecode(stored));
  }

  static Future<void> _write(Map<String, int> ids) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_key, jsonEncode(ids));
  }
}
