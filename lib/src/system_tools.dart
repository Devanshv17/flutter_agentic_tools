import 'dart:io' show Platform;

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter_agentic/flutter_agentic.dart';

/// System info tools — platform, OS version, locale, current time zone.
class SystemTools {
  SystemTools._();

  /// Describes the device/platform the app is running on.
  static final GenesisTool info = GenesisTool.define(
    name: 'system_info',
    description:
        'Returns the platform (android/ios/macos/…), OS version, locale, and '
        'time zone of the device the app runs on. Call this when the answer '
        'depends on what device or locale the user has.',
    params: {},
    execute: (args) async {
      if (kIsWeb) {
        return {'platform': 'web'};
      }
      return {
        'platform': Platform.operatingSystem,
        'osVersion': Platform.operatingSystemVersion,
        'locale': Platform.localeName,
        'timeZone': DateTime.now().timeZoneName,
        'utcOffsetHours': DateTime.now().timeZoneOffset.inMinutes / 60.0,
        'processors': Platform.numberOfProcessors,
      };
    },
  );

  static List<GenesisTool> get all => [info];
}
