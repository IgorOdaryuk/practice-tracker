import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../viewmodels/history_view_model.dart';
import '../viewmodels/report_view_model.dart';
import '../viewmodels/rewards_view_model.dart';
import '../viewmodels/access_view_model.dart';
import '../viewmodels/streak_view_model.dart';
import 'path/your_path_screen.dart';
import 'paywall/paywall_view.dart';
import 'practice/practice_screen.dart';
import 'report/report_screen.dart';
import 'report/rewards_screen.dart';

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
        hasAccess ? const ReportScreen() : const PaywallView(),
        const RewardsScreen(),
      ];

  void _onSelect(int index) {
    setState(() => _index = index);
    // Refresh the data a tab shows when it becomes visible.
    if (index == 2) {
      context.read<ReportViewModel>().load();
      context.read<StreakViewModel>().load();
      context.read<HistoryViewModel>().load();
    }
    if (index == 3) context.read<RewardsViewModel>().load();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: IndexedStack(
        index: _index,
        children: _tabs(context.watch<AccessViewModel>().hasAccess),
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _index,
        onDestinationSelected: _onSelect,
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.route_outlined),
            selectedIcon: Icon(Icons.route),
            label: 'Path',
          ),
          NavigationDestination(
            icon: Icon(Icons.timer_outlined),
            selectedIcon: Icon(Icons.timer),
            label: 'Practice',
          ),
          NavigationDestination(
            icon: Icon(Icons.bar_chart_outlined),
            selectedIcon: Icon(Icons.bar_chart),
            label: 'Report',
          ),
          NavigationDestination(
            icon: Icon(Icons.emoji_events_outlined),
            selectedIcon: Icon(Icons.emoji_events),
            label: 'Rewards',
          ),
        ],
      ),
    );
  }
}
