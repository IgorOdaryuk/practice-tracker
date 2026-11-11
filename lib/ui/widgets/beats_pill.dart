import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../utils/number_format.dart';
import '../../theme/app_theme.dart';
import '../../viewmodels/rewards_view_model.dart';
import 'reward_glyphs.dart';

/// Small note-and-number balance chip, shown in app bars.
class BeatsPill extends StatelessWidget {
  const BeatsPill({super.key});

  @override
  Widget build(BuildContext context) {
    final beats = context.watch<RewardsViewModel>().beats;
    return Container(
      margin: const EdgeInsets.only(right: 12),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(40),
        border: Border.all(color: Colors.white.withValues(alpha: 0.16)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const BeatsNote(size: 14, color: AppColors.sun),
          const SizedBox(width: 5),
          Text(
            groupThousands(beats),
            style: const TextStyle(
              fontFamily: fontFamily,
              color: Colors.white,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}
