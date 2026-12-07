import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// What the home screen widget shows: today's minutes against the goal, the
/// streak and today's plan. Written by the app, read by the iOS widget
/// through a shared app group. The widget never opens the database itself.
class HomeWidgetSnapshot {
  const HomeWidgetSnapshot({
    required this.day,
    required this.todayMinutes,
    required this.goalMinutes,
    required this.streak,
    required this.plan,
  });

  /// Midnight of the day these numbers are for. The widget shows zero for
  /// today once the clock has moved past it.
  final DateTime day;
  final int todayMinutes;
  final int goalMinutes;
  final int streak;
  final List<HomeWidgetPlanLine> plan;

  Map<String, Object?> toMap() => {
    'day':
        '${day.year.toString().padLeft(4, '0')}-'
        '${day.month.toString().padLeft(2, '0')}-'
        '${day.day.toString().padLeft(2, '0')}',
    'todayMinutes': todayMinutes,
    'goalMinutes': goalMinutes,
    'streak': streak,
    'plan': [for (final line in plan) line.toMap()],
  };

  @override
  bool operator ==(Object other) =>
      other is HomeWidgetSnapshot &&
      jsonEncode(other.toMap()) == jsonEncode(toMap());

  @override
  int get hashCode => jsonEncode(toMap()).hashCode;
}

class HomeWidgetPlanLine {
  const HomeWidgetPlanLine({
    required this.name,
    required this.doneMinutes,
    required this.minutes,
  });

  final String name;
  final int doneMinutes;
  final int minutes;

  Map<String, Object?> toMap() => {
    'name': name,
    'done': doneMinutes,
    'minutes': minutes,
  };
}

/// Sends snapshots to the widget. Platforms without the native side (tests,
/// Android, desktop) are skipped quietly: the widget is extra, never a reason
/// for the app to fail.
class HomeWidgetBridge {
  HomeWidgetBridge({MethodChannel? channel})
    : _channel = channel ?? const MethodChannel('practice_journal/widget');

  final MethodChannel _channel;
  HomeWidgetSnapshot? _last;

  Future<void> publish(HomeWidgetSnapshot snapshot) async {
    if (snapshot == _last) return;
    _last = snapshot;
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.iOS) return;
    try {
      await _channel.invokeMethod<void>('update', jsonEncode(snapshot.toMap()));
    } on MissingPluginException {
      // No native side in this build.
    } on PlatformException {
      // A failed write only leaves the widget a little behind.
    }
  }
}
