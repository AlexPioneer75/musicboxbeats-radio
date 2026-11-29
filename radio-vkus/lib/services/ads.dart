import 'package:flutter/foundation.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart' show MobileAds;

/// AdMob работает только на Android (и iOS). На Windows — свои баннеры.
class AdsService {
  static bool get admobEnabled =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  static Future<void> init() async {
    if (!admobEnabled) return;
    try {
      await MobileAds.instance.initialize();
    } catch (_) {
      // реклама не должна ломать запуск приложения
    }
  }
}
