import 'dart:async';

import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:timezone/data/latest_all.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;

import '../core/strings.dart';

/// Daily on-device reminders.
///
/// Push notifications would need a server, which Spark does not provide, so the
/// app schedules one local notification per day on the phone itself. That keeps
/// the retention nudge without any backend.
class Reminders {
  Reminders._();

  static final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();
  static const int _reminderId = 1200;
  static bool _ready = false;

  static Future<void> init() async {
    try {
      tz_data.initializeTimeZones();
      final name = await FlutterTimezone.getLocalTimezone();
      tz.setLocalLocation(tz.getLocation(name.identifier));
    } catch (_) {
      // Falling back to UTC only shifts the hour; the reminder still fires.
    }

    const android = AndroidInitializationSettings('@mipmap/ic_launcher');
    const settings = InitializationSettings(android: android);
    try {
      await _plugin.initialize(settings: settings);
      _ready = true;
    } catch (_) {
      _ready = false;
    }
  }

  static Future<bool> requestPermission() async {
    if (!_ready) return false;
    final android = _plugin
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >();
    final granted = await android?.requestNotificationsPermission();
    return granted ?? false;
  }

  static const NotificationDetails _details = NotificationDetails(
    android: AndroidNotificationDetails(
      'daily_reminder',
      'التذكير اليومي',
      channelDescription: 'تذكير واحد يومياً لتسجيل العادات',
      importance: Importance.defaultImportance,
      priority: Priority.defaultPriority,
    ),
  );

  static Future<void> schedule(int minutesFromMidnight) async {
    if (!_ready) return;
    await _plugin.cancel(id: _reminderId);

    final now = tz.TZDateTime.now(tz.local);
    var when = tz.TZDateTime(
      tz.local,
      now.year,
      now.month,
      now.day,
      minutesFromMidnight ~/ 60,
      minutesFromMidnight % 60,
    );
    if (!when.isAfter(now)) when = when.add(const Duration(days: 1));

    try {
      await _plugin.zonedSchedule(
        id: _reminderId,
        title: S.appName,
        body: S.reminderBody,
        scheduledDate: when,
        notificationDetails: _details,
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
        matchDateTimeComponents: DateTimeComponents.time,
      );
    } catch (_) {
      // Never let a notification failure block saving the preference.
    }
  }

  static Future<void> cancel() async {
    if (!_ready) return;
    await _plugin.cancel(id: _reminderId);
  }
}
