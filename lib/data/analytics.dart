import 'dart:convert';
import 'dart:io' show ContentType, HttpClient, Platform;
import 'dart:math';

import 'package:flutter/foundation.dart' show kIsWeb, kReleaseMode;
import 'package:flutter/widgets.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Anonymous product analytics sent straight to PostHog's capture API.
///
/// No SDK, no native code, no device identifiers: the only id is a random
/// UUID made on first launch and kept in shared preferences, so one install's
/// events can be grouped without knowing who the person is. Properties must
/// never carry personal data.
///
/// Release builds on iOS/Android only, so debug runs, simulators launched from
/// the command line and widget tests never count. Fire and forget: a failed
/// send is dropped and never reaches the UI.
class Analytics {
  Analytics._();

  static const _key = 'phc_wTg7MYDJbEg6NPZk5vHzA3wCPrU6iYcRPA6yAy6JgxpC';
  static const _host = 'us.i.posthog.com';
  static const _idKey = 'analytics_install_id';

  /// Mirrors `version:` in pubspec.yaml; a test keeps the two in step.
  static const appVersion = '1.0.3';
  static const appBuild = '11';

  static Future<String>? _id;

  static bool get _enabled =>
      _key.isNotEmpty &&
      kReleaseMode &&
      !kIsWeb &&
      (Platform.isIOS || Platform.isAndroid) &&
      !Platform.environment.containsKey('FLUTTER_TEST');

  static Future<String> _installId() => _id ??= () async {
        try {
          final prefs = await SharedPreferences.getInstance();
          final existing = prefs.getString(_idKey);
          if (existing != null) return existing;
          final fresh = _uuid();
          await prefs.setString(_idKey, fresh);
          return fresh;
        } catch (_) {
          return _uuid();
        }
      }();

  static String _uuid() {
    final r = Random.secure();
    final b = List<int>.generate(16, (_) => r.nextInt(256));
    b[6] = (b[6] & 0x0f) | 0x40;
    b[8] = (b[8] & 0x3f) | 0x80;
    final h = b.map((x) => x.toRadixString(16).padLeft(2, '0')).join();
    return '${h.substring(0, 8)}-${h.substring(8, 12)}-${h.substring(12, 16)}-'
        '${h.substring(16, 20)}-${h.substring(20)}';
  }

  static void track(String event, [Map<String, Object?> props = const {}]) {
    if (!_enabled) return;
    _send(event, props).catchError((Object _) {});
  }

  static void screen(String name) => track(r'$screen', {r'$screen_name': name});

  static Future<void> _send(String event, Map<String, Object?> props) async {
    final id = await _installId();
    final body = jsonEncode({
      'api_key': _key,
      'event': event,
      'distinct_id': id,
      'timestamp': DateTime.now().toUtc().toIso8601String(),
      'properties': {
        ...props,
        'app': 'practice_journal',
        r'$app_version': appVersion,
        r'$app_build': appBuild,
        r'$os': Platform.isIOS ? 'iOS' : Platform.operatingSystem,
        r'$os_version': Platform.operatingSystemVersion,
        r'$lib': 'practice-journal-dart',
        r'$process_person_profile': false,
      },
    });
    final client = HttpClient()..connectionTimeout = const Duration(seconds: 10);
    try {
      final req = await client.postUrl(Uri.https(_host, '/i/v0/e/'));
      req.headers.contentType = ContentType.json;
      req.write(body);
      final res = await req.close();
      await res.drain<void>();
    } finally {
      client.close();
    }
  }
}

/// Records [event] once, when [child] first appears.
class TrackOnShow extends StatefulWidget {
  const TrackOnShow({
    super.key,
    required this.event,
    this.props = const {},
    required this.child,
  });

  final String event;
  final Map<String, Object?> props;
  final Widget child;

  @override
  State<TrackOnShow> createState() => _TrackOnShowState();
}

class _TrackOnShowState extends State<TrackOnShow> {
  @override
  void initState() {
    super.initState();
    Analytics.track(widget.event, widget.props);
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
