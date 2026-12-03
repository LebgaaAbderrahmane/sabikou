import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';

import '../core/strings.dart';
import 'reminders.dart';

/// Background messages are shown by the system because the server sends a
/// notification payload. This handler exists so the plugin is initialised
/// before the first message, and can grow into data-only handling later.
@pragma('vm:entry-point')
Future<void> pushBackgroundHandler(RemoteMessage message) async {}

class Push {
  Push._();

  static bool _started = false;

  static void registerBackground() {
    if (kIsWeb) return;
    FirebaseMessaging.onBackgroundMessage(pushBackgroundHandler);
  }

  /// Called once the person is signed in. The OS prompt only appears the first
  /// time; a denied permission simply leaves push off and local reminders as
  /// they were.
  static Future<void> init() async {
    if (kIsWeb || _started) return;
    _started = true;
    final messaging = FirebaseMessaging.instance;
    try {
      final settings = await messaging.requestPermission(
        alert: true,
        badge: true,
        sound: true,
      );
      if (settings.authorizationStatus == AuthorizationStatus.denied) return;

      // The token is still what FCM HTTP v1 targets; the newer registration
      // stream returns an installation id and would need a different sender.
      // ignore: deprecated_member_use
      final token = await messaging.getToken();
      if (token != null) await _saveToken(token);
      // ignore: deprecated_member_use
      messaging.onTokenRefresh.listen(_saveToken);
      FirebaseMessaging.onMessage.listen(_showForeground);
    } catch (error) {
      debugPrint('push init failed: $error');
    }
  }

  /// Removes this device from the departing account before signing out, so a
  /// token can never keep receiving another person's group messages.
  static Future<void> unregister() async {
    if (kIsWeb) return;
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return;
    try {
      // ignore: deprecated_member_use
      final token = await FirebaseMessaging.instance.getToken();
      if (token == null) return;
      await FirebaseFirestore.instance
          .collection('users')
          .doc(user.uid)
          .collection('devices')
          .doc(token)
          .delete();
    } catch (error) {
      debugPrint('push unregister failed: $error');
    }
  }

  static Future<void> _saveToken(String token) async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return;
    try {
      await FirebaseFirestore.instance
          .collection('users')
          .doc(user.uid)
          .collection('devices')
          .doc(token)
          .set({
            'token': token,
            'platform': defaultTargetPlatform.name,
            'updatedAt': FieldValue.serverTimestamp(),
          }, SetOptions(merge: true));
    } catch (error) {
      debugPrint('push token save failed: $error');
    }
  }

  /// FCM does not draw notifications while the app is in the foreground, so
  /// reuse the local notification channel.
  static Future<void> _showForeground(RemoteMessage message) async {
    final notification = message.notification;
    if (notification == null) return;
    await Reminders.showNow(
      title: notification.title ?? S.appName,
      body: notification.body ?? '',
    );
  }
}
