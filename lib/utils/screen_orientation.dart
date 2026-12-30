import 'dart:ui';

import 'package:flutter/services.dart';

/// Keeps phones upright. Tablets can be turned, because they have enough room
/// for the app in both directions.
Future<void> setDefaultOrientations() {
  final view = PlatformDispatcher.instance.implicitView;
  final isTablet = view != null &&
      view.physicalSize.shortestSide / view.devicePixelRatio >= 600;
  return SystemChrome.setPreferredOrientations(isTablet
      ? const []
      : const [DeviceOrientation.portraitUp, DeviceOrientation.portraitDown]);
}
