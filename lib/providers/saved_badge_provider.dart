import 'package:badgemagic/models/data.dart';
import 'dart:convert';
import 'dart:io';
import 'package:badgemagic/models/messages.dart';
import 'package:badgemagic/models/mode.dart';
import 'package:badgemagic/models/speed.dart';
import 'package:badgemagic/storage/badge_text_storage.dart';
import 'package:badgemagic/others/byte_array_utils.dart';
import 'package:badgemagic/others/converters.dart';
import 'package:badgemagic/others/file_helper.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path_provider/path_provider.dart';

Map<int, Speed> speedMap = {
  1: Speed.one,
  2: Speed.two,
  3: Speed.three,
  4: Speed.four,
  5: Speed.five,
  6: Speed.six,
  7: Speed.seven,
  8: Speed.eight,
};

Map<int, Mode> modeValueMap = {
  0: Mode.left,
  1: Mode.right,
  2: Mode.up,
  3: Mode.down,
  4: Mode.fixed,
  5: Mode.animation,
  6: Mode.snowflake,
  7: Mode.picture,
  8: Mode.laser,
  9: Mode.pacman,
  10: Mode.chevronleft,
  11: Mode.diamond,
  12: Mode.brokenhearts,
  13: Mode.cupid,
  14: Mode.feet,
};

class SavedBadgeProvider extends ChangeNotifier {
  Converters converters = Converters();
  FileHelper fileHelper = FileHelper();

  /// Saves the badge and returns whether it was written.
  Future<bool> saveBadgeData(String filename, String message, bool isFlash,
      bool isMarquee, bool isInvert, int? speed, int animation) async {
    Data data = await getBadgeData(
      message,
      isFlash,
      isMarquee,
      isInvert,
      speedMap[speed] ?? Speed.one,
      modeValueMap[animation]!,
    );

    if (!await fileHelper.saveBadgeData(data, filename, isInvert)) {
      return false;
    }

    await BadgeTextStorage.saveOriginalText('$filename.json', message);

    logger.d('Saved badge with original text: $message');
    return true;
  }

  Future<void> updateBadgeData(String filename, String message, bool isFlash,
      bool isMarquee, bool isInvert, int? speed, int animation) async {
    String cleanFilename = filename;
    if (cleanFilename.endsWith('.json')) {
      cleanFilename = cleanFilename.substring(0, cleanFilename.length - 5);
    }

    logger.i('Updating existing badge: $cleanFilename');

    Data data = await getBadgeData(
      message,
      isFlash,
      isMarquee,
      isInvert,
      speedMap[speed] ?? Speed.one,
      modeValueMap[animation]!,
    );

    try {
      final directory = await getApplicationDocumentsDirectory();
      final filePath = '${directory.path}/$cleanFilename.json';

      File file = File(filePath);
      if (await file.exists()) {
        logger.i('Found existing badge file to update: $filePath');

        Map<String, dynamic> jsonData = data.toJson();
        jsonData['messages'][0]['invert'] = isInvert;
        String jsonString = jsonEncode(jsonData);

        await file.writeAsString(jsonString);

        final cacheKey = '$cleanFilename.json';
        final cache = fileHelper.imageCacheProvider.savedBadgeCache;
        final existingIndex =
            cache.indexWhere((entry) => entry.key == cacheKey);

        if (existingIndex >= 0) {
          logger.i('Updating existing badge in cache: $cacheKey');
          cache[existingIndex] = MapEntry(cacheKey, jsonData);
        }

        await BadgeTextStorage.saveOriginalText('$cleanFilename.json', message);
        fileHelper.imageCacheProvider.notify();

        logger.i('Successfully updated badge: $cleanFilename');
      } else {
        logger.e('Badge file not found for updating: $filePath');
        fileHelper.saveBadgeData(data, cleanFilename, isInvert);
        await BadgeTextStorage.saveOriginalText('$cleanFilename.json', message);
      }
    } catch (e) {
      logger.e('Error updating badge: $e');
      fileHelper.saveBadgeData(data, cleanFilename, isInvert);
      await BadgeTextStorage.saveOriginalText('$cleanFilename.json', message);
    }

    logger.d('Updated badge with new text: $message');
  }

  Future<Data> getBadgeData(String text, bool flash, bool marq, bool isInverted,
      Speed speed, Mode mode) async {
    List<String> message = await converters.messageTohex(text, isInverted);
    Data data = Data(messages: [
      Message(
        text: message,
        flash: flash,
        marquee: marq,
        speed: speed,
        mode: mode,
      )
    ]);
    return data;
  }
}
