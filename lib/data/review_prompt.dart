import 'package:in_app_review/in_app_review.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Asks for an App Store rating with the system sheet, once, after the user
/// has saved their third practice session.
///
/// Only the system prompt is used: no pre-prompt of our own and no jump to the
/// store page. Apple rate-limits the sheet on top of this and may show nothing
/// at all, which is fine; from our side the request is made exactly once.
class ReviewPrompt {
  ReviewPrompt({
    Future<bool> Function()? isAvailable,
    Future<void> Function()? request,
  })  : _isAvailable = isAvailable ?? InAppReview.instance.isAvailable,
        _request = request ?? InAppReview.instance.requestReview;

  /// The saved session that triggers the request.
  static const int sessionsBeforeAsking = 3;

  static const String _kSavedSessions = 'review_saved_sessions';
  static const String _kAsked = 'review_prompt_asked';

  final Future<bool> Function() _isAvailable;
  final Future<void> Function() _request;

  /// Counts one saved session and, on the third, asks for a rating.
  /// Returns true when the system prompt was requested by this call.
  /// Never throws: a rating prompt must not get in the way of saving practice.
  Future<bool> sessionSaved() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      if (prefs.getBool(_kAsked) ?? false) return false;
      final saved = (prefs.getInt(_kSavedSessions) ?? 0) + 1;
      await prefs.setInt(_kSavedSessions, saved);
      if (saved < sessionsBeforeAsking) return false;
      if (!await _isAvailable()) return false;
      await prefs.setBool(_kAsked, true);
      await _request();
      return true;
    } catch (_) {
      return false;
    }
  }
}
