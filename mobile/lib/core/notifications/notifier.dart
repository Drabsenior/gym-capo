import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/data/latest.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

/// Local notifications: "rest is over" (even when the phone is locked) and
/// "milestone reached".
abstract interface class Notifier {
  /// [timezone] is the phone's IANA zone ("Africa/Addis_Ababa"), so daily
  /// reminders fire at local time.
  Future<void> init({String? timezone});
  Future<void> requestPermission();
  Future<void> scheduleRestEnd(DateTime at);

  /// Cancels the pending rest notification.
  Future<void> cancel();

  /// Posts a milestone right away. It stays in the notification list, so
  /// it's there to admire later.
  Future<void> showMilestone(String title);

  /// Every morning: "today's plan is ready". Scheduling again replaces it,
  /// so it's safe to call on every sign-in.
  Future<void> scheduleDailyPlanReminder({int hour = 7, int minute = 30});

  Future<void> cancelDailyPlanReminder();

  /// Mondays at 8: "your week in review is ready".
  Future<void> scheduleWeeklyReviewReminder();

  Future<void> cancelWeeklyReviewReminder();
}

/// Schedules local notifications with the OS. Once scheduled, the OS fires
/// them at the right time whether or not the app is still running.
///
/// Every call swallows errors: a missing permission must never stop someone
/// logging a set.
class LocalNotifier implements Notifier {
  final _plugin = FlutterLocalNotificationsPlugin();
  static const _id = 7;
  static const _planId = 8;
  static const _reviewId = 9;
  var _milestoneId = 1000;
  static const _lines = [
    'Rest is over. The barbell is getting lonely.',
    'Break time is done. Your next set is waiting.',
    'Rest over! Hydrated? Good. Back to it.',
    'That was a nice rest. Now go earn the next one.',
  ];

  static const _details = NotificationDetails(
    android: AndroidNotificationDetails(
      'rest_timer',
      'Rest timer',
      channelDescription: 'Tells you when your rest between sets is over',
      importance: Importance.high,
      priority: Priority.high,
    ),
    iOS: DarwinNotificationDetails(presentSound: true, presentBanner: true),
  );

  @override
  Future<void> init({String? timezone}) => _guard(() async {
    tzdata.initializeTimeZones();
    if (timezone != null) tz.setLocalLocation(tz.getLocation(timezone));
    await _plugin.initialize(
      settings: const InitializationSettings(
        android: AndroidInitializationSettings('@mipmap/ic_launcher'),
        // Ask for permission later, when the first workout starts,
        // not on app launch.
        iOS: DarwinInitializationSettings(
          requestAlertPermission: false,
          requestBadgePermission: false,
          requestSoundPermission: false,
        ),
      ),
    );
  });

  @override
  Future<void> requestPermission() => _guard(() async {
    await _plugin
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >()
        ?.requestNotificationsPermission();
    await _plugin
        .resolvePlatformSpecificImplementation<
          IOSFlutterLocalNotificationsPlugin
        >()
        ?.requestPermissions(alert: true, sound: true);
  });

  @override
  Future<void> scheduleRestEnd(DateTime at) => _guard(() async {
    await _plugin.cancel(id: _id);
    final android = _plugin
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >();
    // Exact alarms need a permission Android 14 doesn't grant by
    // default; without it the OS may deliver a little late.
    final exact = await android?.canScheduleExactNotifications() ?? true;
    await _plugin.zonedSchedule(
      id: _id,
      scheduledDate: tz.TZDateTime.from(at.toUtc(), tz.UTC),
      notificationDetails: _details,
      androidScheduleMode: exact
          ? AndroidScheduleMode.exactAllowWhileIdle
          : AndroidScheduleMode.inexactAllowWhileIdle,
      title: 'Rest over 💪',
      body: _lines[Random().nextInt(_lines.length)],
    );
  });

  @override
  Future<void> cancel() => _guard(() => _plugin.cancel(id: _id));

  static const _milestoneDetails = NotificationDetails(
    android: AndroidNotificationDetails(
      'milestones',
      'Milestones',
      channelDescription: 'When you reach a goal you set',
      importance: Importance.defaultImportance,
    ),
    // The app shows its own celebration on screen, so in the foreground
    // the notification only goes to the list, not a banner on top of it.
    iOS: DarwinNotificationDetails(presentBanner: false, presentList: true),
  );

  @override
  Future<void> showMilestone(String title) => _guard(
    () => _plugin.show(
      id: _milestoneId++,
      title: 'Milestone unlocked 🏆',
      body: '$title. Told you so.',
      notificationDetails: _milestoneDetails,
    ),
  );

  static const _planDetails = NotificationDetails(
    android: AndroidNotificationDetails(
      'daily_plan',
      'Daily plan',
      channelDescription: "A morning nudge with today's plan",
    ),
    iOS: DarwinNotificationDetails(),
  );

  @override
  Future<void> scheduleDailyPlanReminder({int hour = 7, int minute = 30}) =>
      _guard(() async {
        final now = tz.TZDateTime.now(tz.local);
        var at = tz.TZDateTime(
          tz.local,
          now.year,
          now.month,
          now.day,
          hour,
          minute,
        );
        if (!at.isAfter(now)) at = at.add(const Duration(days: 1));
        await _plugin.zonedSchedule(
          id: _planId,
          scheduledDate: at,
          notificationDetails: _planDetails,
          // A few minutes late is fine for a morning nudge, so no
          // exact-alarm permission is needed.
          androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
          // Repeat every day at this time.
          matchDateTimeComponents: DateTimeComponents.time,
          title: "Today's plan is ready 📋",
          body: 'Your coach sorted it while you slept. Tap to see it.',
        );
      });

  @override
  Future<void> cancelDailyPlanReminder() =>
      _guard(() => _plugin.cancel(id: _planId));

  @override
  Future<void> scheduleWeeklyReviewReminder() => _guard(() async {
    final now = tz.TZDateTime.now(tz.local);
    var at = tz.TZDateTime(tz.local, now.year, now.month, now.day, 8);
    // The next Monday at 8 (today, if it's Monday before 8).
    while (at.weekday != DateTime.monday || !at.isAfter(now)) {
      at = at.add(const Duration(days: 1));
    }
    await _plugin.zonedSchedule(
      id: _reviewId,
      scheduledDate: at,
      notificationDetails: _planDetails,
      androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
      matchDateTimeComponents: DateTimeComponents.dayOfWeekAndTime,
      title: 'Your week in review 📊',
      body: 'Workouts, weight, food and steps, in one look.',
    );
  });

  @override
  Future<void> cancelWeeklyReviewReminder() =>
      _guard(() => _plugin.cancel(id: _reviewId));

  Future<void> _guard(Future<void> Function() action) async {
    try {
      await action();
    } catch (e) {
      debugPrint('Notifier: $e');
    }
  }
}
