import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../utils/number_format.dart';
import '../../theme/app_theme.dart';
import '../../viewmodels/rewards_view_model.dart';
import 'design_kit.dart' show kPagePadding;
import 'glass.dart';

/// Small note-and-number balance chip, shown in app bars.
class BeatsPill extends StatelessWidget {
  const BeatsPill({super.key});

  @override
  Widget build(BuildContext context) {
    final beats = context.watch<RewardsViewModel>().beats;
    return Padding(
      // 20 on the right like the page padding, so the pill ends where the cards
      // below it end.
      padding: const EdgeInsets.only(right: kPagePadding),
      child: Glass(
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              '${groupThousands(beats)} Beats',
              style: const TextStyle(
                fontFamily: fontFamily,
                color: Colors.white,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
