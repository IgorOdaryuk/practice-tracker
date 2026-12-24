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

  /// Shown on Path, Report and Rewards when the click was running as the tab
  /// opened. Kept after a stop from it, so it reads as on/off, not as a
  /// banner that disappears under the finger.
  bool _metronomeSwitch = false;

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
    // The click keeps going under the other tabs (a player with both hands on
    // the instrument is not tapping around). Those tabs get a small switch
    // instead; it stays after a stop so the click can go back on from there.
    _metronomeSwitch = index != 1 && context.read<MetronomeViewModel>().playing;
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
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (_index != 1 &&
                (_metronomeSwitch ||
                    context.watch<MetronomeViewModel>().playing))
              const _MetronomeSwitch(),
            _navBar(),
          ],
        ),
      ),
    );
  }

  // Same side inset as the cards above it, so the bar is exactly as wide.
  Widget _navBar() => Padding(
    padding: const EdgeInsets.fromLTRB(kPagePadding, 4, kPagePadding, 4),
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
  );
}

/// The click's on/off on the tabs away from Practice: tempo and one button.
class _MetronomeSwitch extends StatelessWidget {
  const _MetronomeSwitch();

  @override
  Widget build(BuildContext context) {
    final metronome = context.watch<MetronomeViewModel>();
    final on = metronome.playing;
    return Padding(
      padding: const EdgeInsets.fromLTRB(kPagePadding, 4, kPagePadding, 0),
      child: GlassCard(
        radius: 28,
        padding: const EdgeInsets.fromLTRB(16, 6, 6, 6),
        child: Row(
          children: [
            Icon(
              Icons.graphic_eq,
              color: on ? AppColors.magenta : AppColors.textDim,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                on
                    ? 'Metronome on · ${metronome.bpm} BPM'
                    : 'Metronome off · ${metronome.bpm} BPM',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontFamily: fontFamily,
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: on ? Colors.white : AppColors.textDim,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ),
            IconButton.filled(
              style: IconButton.styleFrom(
                backgroundColor: AppColors.violetDeep,
                foregroundColor: Colors.white,
                fixedSize: const Size(44, 44),
              ),
              tooltip: on ? 'Stop the click' : 'Start the click',
              icon: Icon(on ? Icons.stop : Icons.play_arrow),
              onPressed: metronome.toggle,
            ),
          ],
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
