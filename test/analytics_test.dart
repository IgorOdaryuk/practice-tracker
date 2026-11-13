import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:practice_tracker/data/analytics.dart';

void main() {
  test('analytics reports the version written in pubspec.yaml', () {
    final line = File('pubspec.yaml')
        .readAsLinesSync()
        .firstWhere((l) => l.startsWith('version:'));
    final parts = line.substring('version:'.length).trim().split('+');
    expect(Analytics.appVersion, parts[0]);
    expect(Analytics.appBuild, parts[1]);
  });

  test('tracking in a test run is a silent no-op', () {
    expect(() => Analytics.track('test_event', {'a': 1}), returnsNormally);
  });
}
