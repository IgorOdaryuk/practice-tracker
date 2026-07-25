import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../viewmodels/history_view_model.dart';
import '../viewmodels/report_view_model.dart';
import '../viewmodels/rewards_view_model.dart';
import '../viewmodels/streak_view_model.dart';
import 'path/your_path_screen.dart';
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
  int _index = 0;

  static const List<Widget> _tabs = [
    YourPathScreen(),
    PracticeScreen(),
    ReportScreen(),
    RewardsScreen(),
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
      body: IndexedStack(index: _index, children: _tabs),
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
