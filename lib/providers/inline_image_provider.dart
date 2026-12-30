import 'dart:ui' as ui;

import 'package:badgemagic/models/clipart.dart';
import 'package:badgemagic/others/byte_array_utils.dart';
import 'package:badgemagic/others/file_helper.dart';
import 'package:badgemagic/others/image_utils.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

class InlineImageProvider extends ChangeNotifier {
  Future<void> reloadSavedBadgeCache() async {
    savedBadgeCache = await FileHelper.readBadgeFiles();
    notifyListeners();
  }

  bool isCacheInitialized = false;

  List<MapEntry<String, Map<String, dynamic>>> savedBadgeCache = [];

  List<String> vectors = [];

  Map<String, Clipart> clipartsCache = {};

  Future<void> initVectors() async {
    vectors.clear();
    try {
      final manifestContent =
          await AssetManifest.loadFromAssetBundle(rootBundle);
      final vectorAssets = manifestContent
          .listAssets()
          .where((key) => key.startsWith('assets/vectors/'))
          .toList();
      vectors.addAll(vectorAssets);
      notifyListeners();
    } catch (e) {
      logger.e('Error loading asset manifest: $e');
    }
  }

  ImageUtils imageUtils = ImageUtils();

  TextEditingController message = TextEditingController();

  TextEditingController getController() => message;

  Map<Object, Uint8List?> imageCache = {};

  /// The key of a saved clipart in [imageCache], or null if it isn't there.
  Object? clipartKey(String filename) {
    for (final key in imageCache.keys) {
      if (key is List && key.isNotEmpty && key[0] == filename) return key;
    }
    return null;
  }

  void notify() {
    notifyListeners();
  }

  void removeFromCache(String filename) {
    clipartsCache.remove(filename);
    imageCache.remove(clipartKey(filename));
    logger.d('Removed from cache: $filename');
    notifyListeners();
  }

  Future<void>? _loading;
  Future<void> generateImageCache() =>
      _loading ??= _generateImageCache().whenComplete(() => _loading = null);

  Future<void> _generateImageCache() async {
    imageCache.clear();
    FileHelper fileHelper = FileHelper();
    await initVectors();
    for (int x = 0; x < vectors.length; x++) {
      ui.Image image = await imageUtils.generateImageView(vectors[x]);
      ByteData? byteData =
          await image.toByteData(format: ui.ImageByteFormat.png);
      var unit8List = byteData!.buffer.asUint8List();
      imageCache[x] = unit8List;
    }
    await fileHelper.loadImageCacheFromFiles();
    isCacheInitialized = true;
    notifyListeners();
  }

  void insertInlineImage(Object key) {
    int index = 0;
    if (key is int) {
      index = key;
    } else if (key is List) {
      index = key[1];
    }
    logger.d('Inserting image at index: $index');
    String placeholder = index < 10 ? '<<0$index>>' : '<<$index>>';
    final target = message;
    int cursorPos = target.selection.baseOffset == -1
        ? target.text.length
        : target.selection.baseOffset;
    String beforeCursor = target.text.substring(0, cursorPos);
    String afterCursor = target.text.substring(cursorPos);
    target.text = beforeCursor + placeholder + afterCursor;
    target.selection = TextSelection.fromPosition(
        TextPosition(offset: cursorPos + placeholder.length));
  }
}
