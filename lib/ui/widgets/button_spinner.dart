import 'package:flutter/cupertino.dart';

/// The wait inside a button: the iOS spinner, whole from its first frame.
///
/// The Material ring starts as a speck and grows, and on a button that had just
/// gone grey a tester saw "a small white dot" under his finger and nothing else
/// (26.12).
class ButtonSpinner extends StatelessWidget {
  const ButtonSpinner({super.key});

  @override
  Widget build(BuildContext context) =>
      const CupertinoActivityIndicator(radius: 11, color: Color(0xFFFFFFFF));
}
