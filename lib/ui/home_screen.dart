import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../data/analytics.dart';
import '../viewmodels/history_view_model.dart';
import '../viewmodels/metronome_view_model.dart';
import '../viewmodels/report_view_model.dart';
import '../viewmodels/rewards_view_model.dart';
import '../viewmodels/access_view_model.dart';
import '../viewmodels/streak_view_model.dart';
import 'path/your_path_screen.dart';
import 'paywall/paywall_view.dart';
import 'practice/practice_screen.dart';
import 'report/report_screen.dart';
import 'report/rewards_screen.dart';
import 'widgets/design_kit.dart';
import '../theme/app_theme.dart';

/// Main shell with three tabs. [IndexedStack] keeps each tab's state (a running
/// timer survives peeking at the report).
class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  // Opens on the timer: it is the one tab that is free forever, so after the
  // trial the app still opens on something that works instead of a paywall.
  int _index = 1;

  /// What the purchase buys is the *record* of the practice — the roadmap and
  /// the report — so those two are swapped for the paywall once the free period
  /// ends. The timer and the Beats stay open on purpose: practising is never
  /// blocked, and the reward counter keeps giving an unpaid user a reason to
  /// come back, which is what makes the locked report worth buying later.
  List<Widget> _tabs(bool hasAccess) => [
    hasAccess ? const YourPathScreen() : const PaywallView(),
    const PracticeScreen(),
    // Open after the free period too: this week stays free, the screen itself
    // offers Pro for the calendar and the full history.
    const ReportScreen(),
    const RewardsScreen(),
  ];

  @override
  void initState() {
    super.initState();
    Analytics.screen(_items[_index].$3);
  }

  void _onSelect(int index) {
    if (index != _index) {
      Analytics.screen(_items[index].$3);
      if (index == 0 && !context.read<AccessViewModel>().hasAccess) {
        Analytics.track('paywall_shown', {
          'reason': _items[index].$3.toLowerCase(),
        });
      }
    }
    setState(() => _index = index);
    // The Practice tab stays alive in the IndexedStack, so its click would keep
    // going under Path, Report or Rewards. Leaving Practice silences it, the
    // same as leaving the app; the session timer itself keeps running.
    if (index != 1) {
      final metronome = context.read<MetronomeViewModel>();
      if (metronome.playing) metronome.stop();
    }
    // Refresh the data a tab shows when it becomes visible.
    if (index == 2) {
      context.read<ReportViewModel>().load();
      context.read<StreakViewModel>().load();
      context.read<HistoryViewModel>().load();
    }
    if (index == 3) context.read<RewardsViewModel>().load();
  }

  static const _items = [
    (Icons.route_outlined, Icons.route, 'Path'),
    (Icons.timer_outlined, Icons.timer, 'Practice'),
    (Icons.bar_chart_outlined, Icons.bar_chart, 'Report'),
    (Icons.emoji_events_outlined, Icons.emoji_events, 'Rewards'),
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: IndexedStack(
        index: _index,
        children: _tabs(context.watch<AccessViewModel>().hasAccess),
      ),
      bottomNavigationBar: SafeArea(
        minimum: const EdgeInsets.only(bottom: 8),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 4),
          child: GlassCard(
            radius: 40,
            padding: const EdgeInsets.all(6),
            child: Row(
              children: [
                for (var i = 0; i < _items.length; i++)
                  Expanded(
                    flex: i == _index ? 15 : 10,
                    child: _NavItem(
                      icon: i == _index ? _items[i].$2 : _items[i].$1,
                      label: _items[i].$3,
                      selected: i == _index,
                      onTap: () => _onSelect(i),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// One slot of the pill bar: the active tab is a filled violet pill with its
/// label beside the icon, the others an icon over a small label.
class _NavItem extends StatelessWidget {
  const _NavItem({
    required this.icon,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final labelStyle = TextStyle(
      fontFamily: fontFamily,
      fontSize: selected ? 14 : 11,
      fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
      color: selected ? Colors.white : AppColors.textDim,
    );
    return Semantics(
      selected: selected,
      button: true,
      child: Material(
        color: selected ? AppColors.violetDeep : Colors.transparent,
        shape: const StadiumBorder(),
        child: InkWell(
          customBorder: const StadiumBorder(),
          onTap: onTap,
          child: SizedBox(
            height: 56,
            child: selected
                ? Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(icon, size: 20, color: Colors.white),
                      const SizedBox(width: 6),
                      Flexible(
                        child: Text(
                          label,
                          maxLines: 1,
                          overflow: TextOverflow.fade,
                          softWrap: false,
                          style: labelStyle,
                        ),
                      ),
                    ],
                  )
                : Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(icon, size: 22, color: AppColors.textDim),
                      const SizedBox(height: 2),
                      Text(
                        label,
                        maxLines: 1,
                        overflow: TextOverflow.fade,
                        softWrap: false,
                        style: labelStyle,
                      ),
                    ],
                  ),
          ),
        ),
      ),
    );
  }
}
