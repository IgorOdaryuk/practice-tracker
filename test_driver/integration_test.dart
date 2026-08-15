import 'dart:io';

import 'package:integration_test/integration_test_driver_extended.dart';

/// Driver for the screenshot run:
///
///     flutter drive \
///       --driver=test_driver/integration_test.dart \
///       --target=integration_test/screenshot_test.dart \
///       -d <device-id>
///
/// Store screenshots are a deliverable that has to be regenerated every time
/// the design moves, so they are produced by the app itself rather than taken
/// by hand.
Future<void> main() async {
  await integrationDriver(
    onScreenshot: (String name, List<int> bytes, [Map<String, Object?>? args]) async {
      final file = File('screenshots/$name.png');
      await file.parent.create(recursive: true);
      await file.writeAsBytes(bytes);
      return true;
    },
  );
}
