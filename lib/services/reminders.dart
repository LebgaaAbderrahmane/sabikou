import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:timezone/data/latest_all.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;

import '../core/strings.dart';

/// Daily on-device reminders.
///
/// Push would need a server, which the free plan does not provide, so the app
/// schedules one local notification per day on the phone itself. One reminder,
/// one channel, no drip campaign.
///
/// Three things this deliberately does *not* do: it never announces other
/// people's results, never shows a missed day, and never fires for a reminder
/// the user turned off.
class Reminders {
  Reminders._();

  static final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();

  /// One id for one reminder. Reusing it means rescheduling always replaces
  /// rather than stacking duplicates.
  static const int _reminderId = 1200;
  static bool _ready = false;

  static Future<void> init() async {
    try {
      tz_data.initializeTimeZones();
      final name = await FlutterTimezone.getLocalTimezone();
      tz.setLocalLocation(tz.getLocation(name.identifier));
    } catch (error) {
      // UTC only shifts the hour; the reminder still fires at the right minute.
      debugPrint('Reminders timezone failed: $error');
    }

    // A notification small icon is drawn as a mask, so the launcher icon would
    // render as a blank square. `ic_stat_mark` is the white silhouette.
    const android = AndroidInitializationSettings('ic_stat_mark');
    const settings = InitializationSettings(android: android);
    try {
      await _plugin.initialize(settings: settings);
      final android = _plugin
          .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin
          >();
      // A fresh id on purpose: Android freezes a channel's importance and
      // sound after creation, so bumping this channel in place would never
      // reach phones that already had the old one.
      await android?.createNotificationChannel(
        const AndroidNotificationChannel(
          'group_push_v2',
          'إشعارات المجموعات',
          description: 'تحدٍّ أو مقرر أو دفعة جماعية في إحدى مجموعاتك',
          importance: Importance.high,
          playSound: true,
          enableVibration: true,
        ),
      );
      _ready = true;
    } catch (error) {
      debugPrint('Reminders init failed: $error');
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

  /// Schedules (or reschedules) the daily reminder for [minutesFromMidnight].
  ///
  /// Inexact on purpose: `exactAllowWhileIdle` needs a special permission on
  /// Android 12+, and a habit nudge does not justify asking for it. Android may
  /// deliver it a few minutes late while the phone is dozing.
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
    } catch (error) {
      // Never let a notification failure block saving the preference.
      debugPrint('Reminders schedule failed: $error');
    }
  }

  static const NotificationDetails _challengeDetails = NotificationDetails(
    android: AndroidNotificationDetails(
      'challenges',
      'التحديات',
      channelDescription: 'تنبيه عند بدء تحدٍّ في مجموعتك',
      importance: Importance.defaultImportance,
      priority: Priority.defaultPriority,
    ),
  );

  static const NotificationDetails _pushDetails = NotificationDetails(
    android: AndroidNotificationDetails(
      'group_push_v2',
      'إشعارات المجموعات',
      channelDescription: 'تحدٍّ أو مقرر أو دفعة جماعية في إحدى مجموعاتك',
      importance: Importance.high,
      priority: Priority.high,
      playSound: true,
      enableVibration: true,
      category: AndroidNotificationCategory.message,
    ),
  );

  /// A push that arrived while the app is open; FCM does not draw those.
  static Future<void> showNow({
    required String title,
    required String body,
  }) async {
    if (!_ready) return;
    try {
      await _plugin.show(
        id: DateTime.now().millisecondsSinceEpoch % 100000,
        title: title,
        body: body,
        notificationDetails: _pushDetails,
      );
    } catch (error) {
      debugPrint('push display failed: $error');
    }
  }

  /// Ids of the challenge alarms we own, so a resync can clear only those and
  /// leave the daily reminder alone.
  static final Set<int> _challengeIds = <int>{};

  static Future<void> syncChallenges(
    List<({int id, String title, String body, DateTime when})> items,
  ) async {
    if (!_ready) return;
    for (final id in _challengeIds) {
      await _plugin.cancel(id: id);
    }
    _challengeIds.clear();

    for (final item in items) {
      if (!item.when.isAfter(DateTime.now())) continue;
      try {
        await _plugin.zonedSchedule(
          id: item.id,
          title: item.title,
          body: item.body,
          scheduledDate: tz.TZDateTime.from(item.when, tz.local),
          notificationDetails: _challengeDetails,
          androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
        );
        _challengeIds.add(item.id);
      } catch (error) {
        debugPrint('challenge reminder failed: $error');
      }
    }
  }

  static const NotificationDetails _habitDetails = NotificationDetails(
    android: AndroidNotificationDetails(
      'habit_reminders',
      'تذكير العادات',
      channelDescription: 'تنبيه العادات التي وضع لها المشرف وقتاً',
      importance: Importance.defaultImportance,
      priority: Priority.defaultPriority,
    ),
  );

  static final Set<int> _habitIds = <int>{};
  static final Set<int> _dutyIds = <int>{};

  /// One reminder per group for the qiyam call: "you are calling" for the person
  /// on duty, "X is calling" for everyone else.
  static Future<void> syncDuty(
    List<({int id, String title, String body, DateTime when})> items,
  ) async {
    if (!_ready) return;
    for (final id in _dutyIds) {
      await _plugin.cancel(id: id);
    }
    _dutyIds.clear();
    for (final item in items) {
      if (!item.when.isAfter(DateTime.now())) continue;
      try {
        await _plugin.zonedSchedule(
          id: item.id,
          title: item.title,
          body: item.body,
          scheduledDate: tz.TZDateTime.from(item.when, tz.local),
          notificationDetails: _challengeDetails,
          androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
        );
        _dutyIds.add(item.id);
      } catch (error) {
        debugPrint('duty reminder failed: $error');
      }
    }
  }

  /// Group-level habit reminders: the admin sets one time and message per habit,
  /// and every member's phone schedules it locally. Re-armed on each launch, so
  /// a change reaches the group the next time each person opens the app.
  static Future<void> syncHabitReminders(
    List<
      ({
        int id,
        String title,
        String body,
        int minutes,
        bool daily,
        List<DateTime> times,
      })
    >
    items,
  ) async {
    if (!_ready) return;
    for (final id in _habitIds) {
      await _plugin.cancel(id: id);
    }
    _habitIds.clear();

    final now = tz.TZDateTime.now(tz.local);
    for (final item in items) {
      if (item.daily) {
        var when = tz.TZDateTime(
          tz.local,
          now.year,
          now.month,
          now.day,
          item.minutes ~/ 60,
          item.minutes % 60,
        );
        if (!when.isAfter(now)) when = when.add(const Duration(days: 1));
        try {
          await _plugin.zonedSchedule(
            id: item.id,
            title: item.title,
            body: item.body,
            scheduledDate: when,
            notificationDetails: _habitDetails,
            androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
            matchDateTimeComponents: DateTimeComponents.time,
          );
          _habitIds.add(item.id);
        } catch (error) {
          debugPrint('habit reminder failed: $error');
        }
        continue;
      }

      for (var i = 0; i < item.times.length; i++) {
        final at = item.times[i];
        final id = item.id + i * 100000;
        try {
          await _plugin.zonedSchedule(
            id: id,
            title: item.title,
            body: item.body,
            scheduledDate: tz.TZDateTime.from(at, tz.local),
            notificationDetails: _habitDetails,
            androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
          );
          _habitIds.add(id);
        } catch (error) {
          debugPrint('habit reminder failed: $error');
        }
      }
    }
  }

  static Future<void> cancel() async {
    if (!_ready) return;
    await _plugin.cancel(id: _reminderId);
  }
}
