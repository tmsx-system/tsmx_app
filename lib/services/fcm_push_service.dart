import 'dart:io';

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';

import 'frappe_service.dart';

@pragma('vm:entry-point')
Future<void> firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  await Firebase.initializeApp();
}

class FcmPushService {
  FcmPushService._();

  static final FcmPushService instance = FcmPushService._();
  bool _ready = false;
  String? _token;

  Future<void> start() async {
    if (_ready) return;
    try {
      await Firebase.initializeApp();
      FirebaseMessaging.onBackgroundMessage(firebaseMessagingBackgroundHandler);
      FirebaseMessaging.instance.onTokenRefresh.listen((token) {
        _token = token;
      });
      _ready = true;
    } catch (_) {
      _ready = false;
    }
  }

  Future<void> registerCurrentToken(FrappeService frappe) async {
    try {
      await start();
      if (!_ready) return;
      await FirebaseMessaging.instance.requestPermission(
        alert: true,
        badge: true,
        sound: true,
      );
      final token = await FirebaseMessaging.instance.getToken();
      if (token == null || token.isEmpty) return;
      _token = token;
      await frappe.callMethod(
        'tmsx_mobile.api.push.register_push_token',
        args: {
          'token': token,
          'platform': Platform.isIOS ? 'ios' : 'android',
        },
      );
    } catch (_) {}
  }

  Future<void> unregister(FrappeService frappe) async {
    final token = _token;
    if (token == null || token.isEmpty) return;
    try {
      await frappe.callMethod(
        'tmsx_mobile.api.push.unregister_push_token',
        args: {'token': token},
      );
    } catch (_) {}
  }
}
