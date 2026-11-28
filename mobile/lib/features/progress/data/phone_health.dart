import 'dart:io' show Platform;

import 'package:flutter/foundation.dart';
import 'package:health/health.dart';

import '../../../core/format/format.dart';

/// The phone's own health store: Apple Health on iOS, Health Connect on
/// Android. Behind an interface so tests (and phones without it) use a
/// stand-in.
abstract interface class PhoneHealth {
  /// "Apple Health" or "Health Connect".
  String get name;

  Future<bool> isAvailable();

  /// Shows the system permission screen. False if the user said no (on
  /// Android). iOS never says whether reading was allowed, so there it is
  /// true and a "no" just looks like an empty history.
  Future<bool> requestAccess();

  /// Total steps per day, from [from] to now.
  Future<Map<DateTime, int>> dailySteps(DateTime from);

  /// The last weigh-in of each day, from [from] to now.
  Future<Map<DateTime, double>> dailyWeights(DateTime from);
}

class DevicePhoneHealth implements PhoneHealth {
  final _health = Health();
  var _configured = false;

  static const _types = [HealthDataType.STEPS, HealthDataType.WEIGHT];

  @override
  String get name => Platform.isIOS ? 'Apple Health' : 'Health Connect';

  Future<void> _configure() async {
    if (_configured) return;
    await _health.configure();
    _configured = true;
  }

  @override
  Future<bool> isAvailable() async {
    try {
      await _configure();
      if (Platform.isAndroid) {
        return await _health.isHealthConnectAvailable();
      }
      return Platform.isIOS;
    } catch (e) {
      debugPrint('PhoneHealth: $e');
      return false;
    }
  }

  @override
  Future<bool> requestAccess() async {
    try {
      await _configure();
      return await _health.requestAuthorization(
        _types,
        permissions: const [HealthDataAccess.READ, HealthDataAccess.READ],
      );
    } catch (e) {
      debugPrint('PhoneHealth: $e');
      return false;
    }
  }

  @override
  Future<Map<DateTime, int>> dailySteps(DateTime from) async {
    await _configure();
    final out = <DateTime, int>{};
    // One call per day: the plugin merges overlapping sources (phone and
    // watch both counting) so a walk isn't counted twice.
    for (
      var day = dateOnly(from);
      !day.isAfter(DateTime.now());
      day = DateTime(day.year, day.month, day.day + 1)
    ) {
      final end = DateTime(day.year, day.month, day.day + 1);
      final steps = await _health.getTotalStepsInInterval(day, end);
      if (steps != null && steps > 0) out[day] = steps;
    }
    return out;
  }

  @override
  Future<Map<DateTime, double>> dailyWeights(DateTime from) async {
    await _configure();
    final points = await _health.getHealthDataFromTypes(
      types: const [HealthDataType.WEIGHT],
      startTime: dateOnly(from),
      endTime: DateTime.now(),
    );
    points.sort((a, b) => a.dateFrom.compareTo(b.dateFrom));
    final out = <DateTime, double>{};
    for (final p in points) {
      final value = p.value;
      if (value is NumericHealthValue) {
        // Later readings overwrite earlier ones: last weigh-in of the day.
        out[dateOnly(p.dateFrom)] =
            (value.numericValue.toDouble() * 10).round() / 10;
      }
    }
    return out;
  }
}

/// For devices (and tests) without a health store.
class NoPhoneHealth implements PhoneHealth {
  const NoPhoneHealth();

  @override
  String get name => 'Health';

  @override
  Future<bool> isAvailable() async => false;

  @override
  Future<bool> requestAccess() async => false;

  @override
  Future<Map<DateTime, int>> dailySteps(DateTime from) async => {};

  @override
  Future<Map<DateTime, double>> dailyWeights(DateTime from) async => {};
}
