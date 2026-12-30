import 'dart:convert';
import 'dart:io';

import 'package:badgemagic/models/clipart.dart';
import 'package:badgemagic/models/data.dart';
import 'package:badgemagic/storage/badge_text_storage.dart';
import 'package:badgemagic/storage/clipart_id_storage.dart';
import 'package:badgemagic/others/byte_array_utils.dart';
import 'package:badgemagic/others/file_storage.dart';
import 'package:badgemagic/others/image_utils.dart';
import 'package:badgemagic/others/toast_utils.dart';
import 'package:badgemagic/providers/inline_image_provider.dart';
import 'package:file_picker/file_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:get_it/get_it.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

class FileHelper {
  final InlineImageProvider imageCacheProvider =
      GetIt.instance<InlineImageProvider>();
  ImageUtils imageUtils = ImageUtils();

  Future<void> generateClipartCache() async {
    imageCacheProvider.clipartsCache.clear();
    final directory = await getApplicationDocumentsDirectory();
    final List<FileSystemEntity> files = directory.listSync();
    for (final file in files) {
      if (file is! File || !file.path.endsWith('.json')) continue;
      try {
        final data = jsonDecode(await file.readAsString());
        if (data is Map && !data.containsKey('pixels')) continue;
        final clipart = Clipart.fromJson(data);
        if (clipart.isEmpty) continue;
        imageCacheProvider.clipartsCache[file.uri.pathSegments.last] = clipart;
      } catch (e) {
        logger.i('Error loading clipart ${file.path}: $e');
      }
    }
  }

  /// Puts the thumbnail of [clipart] into the cache. An existing entry keeps
  /// its key, because the placeholders in messages refer to it.
  Future<void> _addClipartToCache(String filename, Clipart clipart) async {
    imageCacheProvider.clipartsCache[filename] = clipart;
    final thumbnail = await imageUtils.convert2DListToUint8List(clipart.matrix);
    final key = imageCacheProvider.clipartKey(filename);
    if (key == null) {
      final id = await ClipartIdStorage.idFor(filename,
          firstId: imageCacheProvider.vectors.length);
      imageCacheProvider.imageCache[[filename, id]] = thumbnail;
    } else {
      imageCacheProvider.imageCache[key] = thumbnail;
    }
    imageCacheProvider.notify();
  }

  /// Writes [clipart] to [filename] and refreshes the caches.
  Future<void> writeClipart(String filename, Clipart clipart) async {
    await FileStorage.write(filename, jsonEncode(clipart));
    await _addClipartToCache(filename, clipart);
  }

  /// Saves a new clipart and returns the name of its file.
  Future<String> saveClipart(Clipart clipart, String customName) async {
    final safeName = customName.replaceAll(RegExp(r'[^a-zA-Z0-9_]'), '_');
    final timestamp = DateTime.now().millisecondsSinceEpoch;
    final filename = 'data_${safeName}_$timestamp.json';
    await writeClipart(filename, clipart);
    return filename;
  }

  Future<void> loadImageCacheFromFiles() async {
    await generateClipartCache();
    await getBadgeDataFiles();
    final directory = await getApplicationDocumentsDirectory();
    final List<FileSystemEntity> files = directory.listSync();

    files.sort((a, b) {
      if (a is File && b is File) {
        return b.lastModifiedSync().compareTo(a.lastModifiedSync());
      }
      return 0;
    });

    await ClipartIdStorage.keepOnly(imageCacheProvider.clipartsCache.keys);
    for (final file in files.whereType<File>()) {
      final name = file.uri.pathSegments.last;
      final clipart = imageCacheProvider.clipartsCache[name];
      if (clipart != null) await _addClipartToCache(name, clipart);
    }
  }

  Future<dynamic> readFromFile(String filename) async {
    try {
      final path = await FileStorage.filePath(filename);
      final file = File(path);
      if (await file.exists()) {
        final content = await file.readAsString();
        return jsonDecode(content);
      } else {
        logger.i('File not found: $path');
        return null;
      }
    } catch (e) {
      logger.i('Error reading from file: $e');
      return null;
    }
  }

  /// Whether [name] contains a path separator, which cannot be part of a
  /// badge file name.
  static bool hasPathSeparator(String name) =>
      name.contains('/') || name.contains('\\');

  /// Saves [data] as `[filename].json` and returns whether it was written.
  Future<bool> saveBadgeData(Data data, String filename, bool invert) async {
    try {
      Map<String, dynamic> jsonData = data.toJson();
      jsonData['messages'][0]['invert'] = invert;
      logger.d('JSON data: $jsonData');
      String jsonString = jsonEncode(jsonData);

      final directory = await getApplicationDocumentsDirectory();
      final filePath = '${directory.path}/$filename.json';

      File file = File(filePath);
      await file.writeAsString(jsonString);

      _updateSavedBadgeCache(filename, jsonData);

      logger.i('Data saved to $filePath');
      return true;
    } catch (e) {
      logger.i('Error saving data: $e');
      return false;
    }
  }

  void _updateSavedBadgeCache(String filename, Map<String, dynamic> jsonData) {
    final cacheKey = "$filename.json";
    final cache = imageCacheProvider.savedBadgeCache;
    final existingIndex = cache.indexWhere((entry) => entry.key == cacheKey);
    if (existingIndex >= 0) {
      logger.i('Updating existing badge in cache: $cacheKey');
      cache[existingIndex] = MapEntry(cacheKey, jsonData);
    } else {
      logger.i('Adding new badge to cache: $cacheKey');
      cache.insert(0, MapEntry(cacheKey, jsonData));
    }
  }

  Future<void> getBadgeDataFiles() async {
    imageCacheProvider.savedBadgeCache = await readBadgeFiles();
  }

  static Future<List<MapEntry<String, Map<String, dynamic>>>>
      readBadgeFiles() async {
    final directory = await getApplicationDocumentsDirectory();
    final files = directory.listSync().whereType<File>().toList();
    final changed = {for (final file in files) file: file.lastModifiedSync()};
    files.sort((a, b) => changed[b]!.compareTo(changed[a]!));
    final badgeDataList = <MapEntry<String, Map<String, dynamic>>>[];

    for (final file in files) {
      if (!file.path.endsWith('.json')) continue;
      try {
        final data = jsonDecode(await file.readAsString());
        if (data is! Map<String, dynamic>) continue;
        final badge = normalizeBadge(data);
        // Keep fields such as invert that the playback model doesn't store.
        Data.fromJson(badge);
        badgeDataList.add(MapEntry(file.uri.pathSegments.last, badge));
      } catch (e) {
        logger.i('Error parsing file ${file.path}: $e');
      }
    }
    return badgeDataList;
  }

  // Older files store one message at the top level. Only wrap actual
  // messages, leaving unrelated JSON (such as the text index) out of the list.
  static Map<String, dynamic> normalizeBadge(Map<String, dynamic> json) {
    if (json.containsKey('messages') || json['text'] is! List) return json;
    return {
      'messages': [
        {
          ...json,
          'speed': json['speed'] ?? '0x70',
          'mode': json['mode'] ?? '0x00'
        },
      ],
    };
  }

  Data jsonToData(Map<String, dynamic> jsonData) =>
      Data.fromJson(normalizeBadge(jsonData));

  Future<void> shareBadgeData(String filename) async {
    try {
      final directory = await getApplicationDocumentsDirectory();
      final filePath = '${directory.path}/$filename';

      File file = File(filePath);
      if (await file.exists()) {
        final result = await SharePlus.instance
            .share(ShareParams(files: [XFile(filePath)]));
        if (result.status == ShareResultStatus.success) {
          logger.i('File shared successfully');
        } else {
          logger.i('Error sharing file');
        }
      } else {
        logger.i('File not found: $filePath');
      }
    } catch (e) {
      logger.i('Error sharing file: $e');
    }
  }

  Future<void> deleteFile(String filename) async {
    try {
      final directory = await getApplicationDocumentsDirectory();
      final filePath = '${directory.path}/$filename';
      File file = File(filePath);
      if (await file.exists()) {
        await file.delete();
        logger.i('File deleted: $filePath');
      } else {
        logger.i('File not found: $filePath');
      }
    } catch (e) {
      logger.i('Error deleting file: $e');
    }
  }

  /// Deletes a file and returns what is needed to bring it back, or null if
  /// there was nothing to delete.
  Future<DeletedFile?> deleteWithUndo(String filename) async {
    final file = File(await FileStorage.filePath(filename));
    if (!await file.exists()) return null;
    final deleted = DeletedFile(
      filename: filename,
      content: await file.readAsString(),
      originalText: await BadgeTextStorage.getOriginalText(filename),
    );
    await file.delete();
    await BadgeTextStorage.deleteOriginalText(filename);
    imageCacheProvider.savedBadgeCache
        .removeWhere((entry) => entry.key == filename);
    imageCacheProvider.removeFromCache(filename);
    return deleted;
  }

  Future<void> restore(DeletedFile deleted) async {
    // The name may have been taken since, for example by saving again.
    var filename = deleted.filename;
    if (await File(await FileStorage.filePath(filename)).exists()) {
      filename = '${await uniqueBadgeName(badgeName(filename))}.json';
    }
    await FileStorage.write(filename, deleted.content);
    if (deleted.originalText.isNotEmpty) {
      await BadgeTextStorage.saveOriginalText(filename, deleted.originalText);
    }
    await reload(filename);
  }

  /// Copies a saved badge and returns the file name of the copy.
  Future<String> duplicateBadge(String filename) async {
    final source = File(await FileStorage.filePath(filename));
    final copy = '${await uniqueBadgeName(badgeName(filename))}.json';
    await FileStorage.write(copy, await source.readAsString());
    final text = await BadgeTextStorage.getOriginalText(filename);
    if (text.isNotEmpty) await BadgeTextStorage.saveOriginalText(copy, text);
    await reload(copy);
    return copy;
  }

  /// Reads one badge or clipart file into the caches.
  Future<void> reload(String filename) async {
    final data = await readFromFile(filename);
    if (data is Map<String, dynamic> && !data.containsKey('pixels')) {
      _updateSavedBadgeCache(badgeName(filename), normalizeBadge(data));
      imageCacheProvider.notify();
    } else {
      await _addClipartToCache(filename, Clipart.fromJson(data));
    }
  }

  /// The name shown for a badge that is stored as [filename].
  static String badgeName(String filename) => filename.endsWith('.json')
      ? filename.substring(0, filename.length - 5)
      : filename;

  /// Returns [name], with a number added if a file already uses it. Some file
  /// systems ignore case, so names that only differ in case count as equal.
  Future<String> uniqueBadgeName(String name) async {
    final directory = await getApplicationDocumentsDirectory();
    final taken = {
      for (final file in directory.listSync())
        file.uri.pathSegments.lastWhere((part) => part.isNotEmpty).toLowerCase()
    };
    var candidate = name;
    for (var n = 2; taken.contains('$candidate.json'.toLowerCase()); n++) {
      candidate = '$name $n';
    }
    return candidate;
  }

  Future<bool> renameBadge(String oldFilename, String newName) async {
    try {
      final directory = await getApplicationDocumentsDirectory();
      final oldPath = '${directory.path}/$oldFilename';
      final newFilename = '$newName.json';
      final newPath = '${directory.path}/$newFilename';

      final oldFile = File(oldPath);
      if (!await oldFile.exists()) {
        logger.w('renameBadge: source file not found: $oldPath');
        return false;
      }
      if (await File(newPath).exists()) {
        logger
            .w('renameBadge: a badge with that name already exists: $newPath');
        return false;
      }

      await oldFile.rename(newPath);
      logger.i('Renamed badge on disk: $oldFilename → $newFilename');

      await BadgeTextStorage.moveOriginalText(oldFilename, newFilename);

      final cache = imageCacheProvider.savedBadgeCache;
      final idx = cache.indexWhere((e) => e.key == oldFilename);
      if (idx >= 0) {
        cache[idx] = MapEntry(newFilename, cache[idx].value);
      }
      imageCacheProvider.notify();

      return true;
    } catch (e) {
      logger.e('Error renaming badge: $e');
      return false;
    }
  }

  Future<bool> importBadgeFromJson(Map<String, dynamic> json) async {
    try {
      Map<String, dynamic> badgeJson;
      String baseName;
      if (json.containsKey('badge') && json.containsKey('name')) {
        badgeJson = Map<String, dynamic>.from(json['badge'] as Map);
        baseName = (json['name'] as String?)?.trim() ?? '';
      } else {
        badgeJson = json;
        baseName = '';
      }
      if (baseName.isEmpty) {
        baseName = 'Imported Badge';
      }
      Data data = Data.fromJson(badgeJson);
      String filename = await _uniqueBadgeFilename(baseName);
      await FileStorage.write('$filename.json', jsonEncode(data.toJson()));
      logger.d('Imported badge from QR: $filename');
      return true;
    } catch (e) {
      logger.i('Error importing badge from QR: $e');
      return false;
    }
  }

  Future<String> _uniqueBadgeFilename(String baseName) async {
    final directory = await getApplicationDocumentsDirectory();
    String candidate = baseName;
    int counter = 1;
    while (await File('${directory.path}/$candidate.json').exists()) {
      candidate = '$baseName ($counter)';
      counter++;
    }
    return candidate;
  }

  Future<bool> importBadgeData(BuildContext context) async {
    try {
      final result = await FilePicker.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['json', 'gif'],
      );

      if (result.isEmpty) {
        ToastUtils().showToast('No file selected');
        return false;
      }

      final pickedFile = result.first;
      File file = File(pickedFile.path!);

      if (file.path.toLowerCase().endsWith('.gif')) {
        final fileName = file.uri.pathSegments.last.replaceAll('.gif', '.json');

        final hexFrames =
            imageUtils.convertGifFramesToLEDHex(await file.readAsBytes());

        Data data = Data.fromJson({
          "messages": [
            {
              "text": hexFrames,
              "flash": false,
              "marquee": false,
              "speed": "0x70",
              "mode": "0x05"
            }
          ],
        });

        await FileStorage.write(fileName, jsonEncode(data.toJson()));

        logger.d('Imported badge: $fileName, data: $data');

        return true;
      } else if (file.path.toLowerCase().endsWith('.json')) {
        Data data = Data.fromJson(jsonDecode(await file.readAsString()));

        await FileStorage.write(pickedFile.name, jsonEncode(data.toJson()));

        logger.d('Imported badge to: ${pickedFile.name}, data: $data');

        return true;
      } else {
        throw Exception('Only .gif and .json are supported!');
      }
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error importing badge: $e')),
        );
      }
      return false;
    }
  }

  Future<bool> importClipart(BuildContext context) async {
    try {
      final result = await FilePicker.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['json'],
      );

      if (result.isEmpty) {
        ToastUtils().showToast('No file selected');
        return false;
      }

      final pickedFile = result.first;
      File file = File(pickedFile.path!);

      String originalName = pickedFile.name;

      String baseName =
          originalName.replaceAll(RegExp(r'\.json$', caseSensitive: false), '');

      String safeName = baseName.replaceAll(RegExp(r'[^a-zA-Z0-9_]'), '_');

      if (safeName.isEmpty || safeName == 'data') {
        safeName = 'Imported_Clipart';
      }

      final clipart = Clipart.fromJson(jsonDecode(await file.readAsString()));
      if (clipart.isEmpty) throw const FormatException('Empty clipart');

      final newFilename = await saveClipart(clipart, safeName);
      logger.d('Clipart imported successfully: $newFilename');
      ToastUtils().showToast('Clipart imported successfully!');
      return true;
    } catch (e) {
      logger.i('Error importing clipart: $e');

      return false;
    }
  }

  Future<void> exportClipart(String filename) async {
    try {
      final directory = await getApplicationDocumentsDirectory();
      final filePath = '${directory.path}/$filename';

      File file = File(filePath);
      if (await file.exists()) {
        String cleanName = 'BadgeMagic_Clipart';

        if (filename.startsWith('data_')) {
          String namePart = filename.substring(5);
          int lastUnderscore = namePart.lastIndexOf('_');

          if (lastUnderscore != -1) {
            String extractedName = namePart.substring(0, lastUnderscore);
            if (extractedName.isNotEmpty) {
              cleanName = extractedName;
            }
          }
        }

        String cleanFilename = '$cleanName.json';

        String fileContent = await file.readAsString();
        final tempDir = await getTemporaryDirectory();
        final tempFilePath = '${tempDir.path}/$cleanFilename';

        File tempFile = File(tempFilePath);
        await tempFile.writeAsString(fileContent);

        final result = await SharePlus.instance
            .share(ShareParams(files: [XFile(tempFilePath)]));

        if (result.status == ShareResultStatus.success) {
          logger.i('Clipart exported successfully as $cleanFilename');
        } else {
          logger.i('Error exporting clipart');
        }
      } else {
        logger.i('Clipart file not found: $filePath');
      }
    } catch (e) {
      logger.i('Error exporting clipart: $e');
    }
  }
}

/// A deleted badge or clipart, kept until it can no longer be restored.
class DeletedFile {
  final String filename;
  final String content;
  final String originalText;

  const DeletedFile({
    required this.filename,
    required this.content,
    required this.originalText,
  });
}
