import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/data/latest.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

/// Tells the user their rest is over, even when the phone is locked.
abstract interface class RestNotifier {
  Future<void> init();
  Future<void> requestPermission();
  Future<void> scheduleRestEnd(DateTime at);
  Future<void> cancel();
}

/// Schedules a local notification with the OS. Once scheduled, the OS fires
/// it at the right time whether or not the app is still running.
///
/// Every call swallows errors: a missing permission must never stop someone
/// logging a set.
class LocalRestNotifier implements RestNotifier {
  final _plugin = FlutterLocalNotificationsPlugin();
  static const _id = 7;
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
  Future<void> init() => _guard(() async {
    tzdata.initializeTimeZones();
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

  Future<void> _guard(Future<void> Function() action) async {
    try {
      await action();
    } catch (e) {
      debugPrint('RestNotifier: $e');
    }
  }
}
