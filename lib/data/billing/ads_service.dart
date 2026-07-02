import 'dart:io' show Platform;

import 'package:app_tracking_transparency/app_tracking_transparency.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:google_mobile_ads/google_mobile_ads.dart';

import '../../core/app_config.dart';

/// Thin wrapper around AdMob initialization and ad unit selection. Uses Google's
/// official **test** unit ids during development; swap in real ids for release.
class AdsService {
  const AdsService._();

  static bool _initialized = false;

  static Future<void> initialize() async {
    if (_initialized || !AppConfig.adsSupported) return;
    await MobileAds.instance.initialize();
    _initialized = true;
  }

  /// On iOS, shows the App Tracking Transparency prompt once. AdMob serves
  /// non-personalized ads until (and unless) the user authorizes tracking.
  /// No-op everywhere else.
  static Future<void> requestTracking() async {
    if (kIsWeb || !Platform.isIOS) return;
    final status = await AppTrackingTransparency.trackingAuthorizationStatus;
    if (status == TrackingStatus.notDetermined) {
      await AppTrackingTransparency.requestTrackingAuthorization();
    }
  }

  /// Google's official test banner unit ids — safe to use in development and
  /// won't risk an AdMob policy strike for clicking your own live ads.
  static String get bannerAdUnitId {
    if (Platform.isAndroid) return 'ca-app-pub-3940256099942544/6300978111';
    if (Platform.isIOS) return 'ca-app-pub-3940256099942544/2934735716';
    return '';
  }
}
