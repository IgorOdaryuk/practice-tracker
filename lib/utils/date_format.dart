/// Lightweight date/time labels for the UI. The project intentionally avoids
/// the `intl` package (one less dependency); these cover the app's needs in
/// plain English, 24-hour time.
const List<String> _months = [
  'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', //
  'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
];
const List<String> _weekdays = [
  'Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun', //
];

/// e.g. `Wed, Jul 15`.
String friendlyDay(DateTime d) =>
    '${_weekdays[d.weekday - 1]}, ${_months[d.month - 1]} ${d.day}';

/// e.g. `Jul 15, 2026`.
String friendlyDate(DateTime d) =>
    '${_months[d.month - 1]} ${d.day}, ${d.year}';

/// 24-hour clock, e.g. `09:05`.
String hhmm(DateTime d) =>
    '${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';
