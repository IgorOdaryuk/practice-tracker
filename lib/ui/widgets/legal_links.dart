import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

/// Public pages the stores require. The privacy policy must be reachable from
/// inside the app as well as from the listing (guideline 5.1.1).
abstract final class LegalUrls {
  static final privacy = Uri.parse(
    'https://igorodaryuk.github.io/practice-tracker-legal/privacy.html',
  );
  static final support = Uri.parse(
    'https://igorodaryuk.github.io/practice-tracker-legal/support.html',
  );
}

/// Opens [url] in the in-app browser. A link that cannot open says so instead
/// of failing silently or throwing.
Future<void> openLegalPage(BuildContext context, Uri url) async {
  final messenger = ScaffoldMessenger.maybeOf(context);
  var opened = false;
  try {
    opened = await launchUrl(url, mode: LaunchMode.inAppBrowserView);
  } catch (_) {
    opened = false;
  }
  if (!opened) {
    messenger?.showSnackBar(
      SnackBar(content: Text("Couldn't open the page. The address is $url")),
    );
  }
}

/// The privacy policy link under the purchase buttons.
class LegalLinks extends StatelessWidget {
  const LegalLinks({super.key});

  @override
  Widget build(BuildContext context) {
    return TextButton(
      onPressed: () => openLegalPage(context, LegalUrls.privacy),
      style: TextButton.styleFrom(foregroundColor: Colors.white60),
      child: const Text('Privacy policy'),
    );
  }
}
