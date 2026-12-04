import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/data/latest_all.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;

/// Books and cancels the daily nudge.
///
/// A seam, as with the store, the share sheet and the audio engine: scheduling
/// a real notification needs an operating system, so what gets scheduled is
/// decided in [ReminderPlan] where it can be tested, and this only carries it
/// out.
abstract interface class ReminderScheduler {
  /// Asks the user for permission. False means they said no, and the app must
  /// take that for an answer.
  Future<bool> requestPermission();

  /// Replaces everything pending with exactly [times].
  Future<void> schedule(List<DateTime> times, {required String body});

  Future<void> cancelAll();
}

class LocalReminderScheduler implements ReminderScheduler {
  final _plugin = FlutterLocalNotificationsPlugin();
  bool _ready = false;

  Future<void> _ensureReady() async {
    if (_ready) return;
    // The scheduler works in "local time" as the timezone database understands
    // it, not as DateTime does, so the database has to be loaded before any
    // date is converted — otherwise every reminder is booked in UTC.
    tz_data.initializeTimeZones();
    await _plugin.initialize(
      settings: const InitializationSettings(
        android: AndroidInitializationSettings('@mipmap/ic_launcher'),
        // Permission is asked for separately, when the user turns reminders on
        // — being prompted on first launch, before the app has shown it is
        // worth hearing from, is how an app gets a permanent no.
        iOS: DarwinInitializationSettings(
          requestAlertPermission: false,
          requestBadgePermission: false,
          requestSoundPermission: false,
        ),
      ),
    );
    _ready = true;
  }

  @override
  Future<bool> requestPermission() async {
    await _ensureReady();
    if (defaultTargetPlatform == TargetPlatform.iOS) {
      final ios = _plugin
          .resolvePlatformSpecificImplementation<
            IOSFlutterLocalNotificationsPlugin
          >();
      return await ios?.requestPermissions(alert: true, sound: true) ?? false;
    }
    final android = _plugin
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >();
    return await android?.requestNotificationsPermission() ?? false;
  }

  @override
  Future<void> schedule(List<DateTime> times, {required String body}) async {
    await _ensureReady();
    await cancelAll();

    const details = NotificationDetails(
      android: AndroidNotificationDetails(
        'practice_reminder',
        'Practice reminder',
        channelDescription: 'A single daily nudge to sit down and play.',
        importance: Importance.high,
        priority: Priority.high,
      ),
      iOS: DarwinNotificationDetails(),
    );

    for (var i = 0; i < times.length; i++) {
      await _plugin.zonedSchedule(
        id: i,
        title: 'Time to play',
        body: body,
        scheduledDate: tz.TZDateTime.from(times[i], tz.local),
        notificationDetails: details,
        // Inexact on purpose: an exact alarm needs a special permission on
        // recent Android, and a practice nudge that lands a few minutes off is
        // no worse for it. Asking for that permission would be hard to justify.
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
      );
    }
  }

  @override
  Future<void> cancelAll() async {
    await _ensureReady();
    await _plugin.cancelAll();
  }
}

/// Accepts everything, schedules nothing. Used in tests and on builds with no
/// notification centre to talk to.
class SilentReminderScheduler implements ReminderScheduler {
  @override
  Future<bool> requestPermission() async => true;

  @override
  Future<void> schedule(List<DateTime> times, {required String body}) async {}

  @override
  Future<void> cancelAll() async {}
}
