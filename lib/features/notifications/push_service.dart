import 'dart:io';
import 'dart:math';

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/site_api.dart';

const _firebaseApiKey = String.fromEnvironment('FIREBASE_ANDROID_API_KEY');
const _firebaseAppId = String.fromEnvironment('FIREBASE_ANDROID_APP_ID');
const _firebaseSenderId = String.fromEnvironment(
  'FIREBASE_MESSAGING_SENDER_ID',
);
const _firebaseProjectId = String.fromEnvironment('FIREBASE_PROJECT_ID');

FirebaseOptions? get _firebaseOptions {
  if (_firebaseApiKey.isEmpty ||
      _firebaseAppId.isEmpty ||
      _firebaseSenderId.isEmpty ||
      _firebaseProjectId.isEmpty) {
    return null;
  }
  return const FirebaseOptions(
    apiKey: _firebaseApiKey,
    appId: _firebaseAppId,
    messagingSenderId: _firebaseSenderId,
    projectId: _firebaseProjectId,
  );
}

@pragma('vm:entry-point')
Future<void> firebaseBackgroundHandler(RemoteMessage message) async {
  final options = _firebaseOptions;
  if (options == null) return;
  if (Firebase.apps.isEmpty) {
    await Firebase.initializeApp(options: options);
  }
}

class PushService {
  PushService({required this._preferences, SiteApi? api})
    : _api = api ?? SiteApi();

  final SharedPreferences _preferences;
  final SiteApi _api;
  bool _ready = false;
  bool _initialized = false;

  static const _enabledKey = 'push_notifications_enabled_v1';
  static const _deviceIdKey = 'push_installation_id_v1';

  bool get configured => _firebaseOptions != null && Platform.isAndroid;
  bool get enabled => _preferences.getBool(_enabledKey) ?? false;

  Future<void> initialize() async {
    if (_initialized) return;
    _initialized = true;
    final options = _firebaseOptions;
    if (options == null || !Platform.isAndroid) return;
    try {
      if (Firebase.apps.isEmpty) {
        await Firebase.initializeApp(options: options);
      }
      FirebaseMessaging.onBackgroundMessage(firebaseBackgroundHandler);
      FirebaseMessaging.instance.onTokenRefresh.listen((token) async {
        if (enabled && token.isNotEmpty) {
          try {
            await _register(token: token, notificationsEnabled: true);
          } catch (error) {
            debugPrint('Push token refresh registration skipped: $error');
          }
        }
      });
      _ready = true;
      if (enabled) {
        final token = await FirebaseMessaging.instance.getToken();
        if (token != null && token.isNotEmpty) {
          await _register(token: token, notificationsEnabled: true);
        }
      }
    } catch (error) {
      debugPrint('Push initialization skipped: $error');
      _ready = false;
    }
  }

  Future<bool> enable() async {
    if (!configured) return false;
    await initialize();
    if (!_ready) return false;

    final permission = await FirebaseMessaging.instance.requestPermission(
      alert: true,
      badge: true,
      sound: true,
    );
    if (permission.authorizationStatus == AuthorizationStatus.denied) {
      return false;
    }

    final token = await FirebaseMessaging.instance.getToken();
    if (token == null || token.isEmpty) return false;
    await _register(token: token, notificationsEnabled: true);
    await _preferences.setBool(_enabledKey, true);
    return true;
  }

  Future<void> disable() async {
    await _preferences.setBool(_enabledKey, false);
    if (!_ready) return;
    try {
      await _register(token: null, notificationsEnabled: false);
    } finally {
      await FirebaseMessaging.instance.deleteToken();
    }
  }

  Future<void> _register({
    required String? token,
    required bool notificationsEnabled,
  }) async {
    await _api.registerDevice({
      'device_id': await _deviceId(),
      'platform': Platform.isAndroid ? 'android' : 'unknown',
      'fcm_token': token,
      'locale': SiteApi.locale,
      'app_version': '0.2.0+14',
      'notifications_enabled': notificationsEnabled,
    });
  }

  Future<String> _deviceId() async {
    final stored = _preferences.getString(_deviceIdKey);
    if (stored != null && stored.isNotEmpty) return stored;
    final random = Random.secure();
    final value = List<int>.generate(
      32,
      (_) => random.nextInt(16),
    ).map((digit) => digit.toRadixString(16)).join();
    await _preferences.setString(_deviceIdKey, value);
    return value;
  }
}
